"""One real, identity-checked display transaction. Never edits config files."""
import argparse
import json
import re
import select
import signal
import sys

import device_probe as P

# Changing the video input may remove the path needed to revert; read only.
SAFE_VCP = set(P.FEATURES) - {'60'}
BACKENDS = {'Niri', 'wlr-randr', 'XRandR', 'KScreen'}
TRANSFORMS = {'normal': 0, '0': 0, '90': 90, '_90': 90, 'rotate90': 90, 'left': 90,
              '180': 180, '_180': 180, 'rotate180': 180, 'inverted': 180,
              '270': 270, '_270': 270, 'rotate270': 270, 'right': 270}
CONFIRM_SECONDS = 20


def orientation(value):
    return TRANSFORMS.get(value.lower() if isinstance(value, str) else '')


def identity(report, request):
    t = report.get('target')
    return (t if report.get('status') == 'resolved' and t and
            P.CONNECTOR.fullmatch(request.get('name') or '') and t['name'] == request['name'] and
            P.model_matches(t.get('model')) and P.clean(request.get('serial')) and
            t.get('serial') == request['serial'] else None)


def mode_arg(mode):
    return f"{mode['width']}x{mode['height']}@{mode['refreshMilliHz']/1000:.3f}"


def display_commands(display, name, kind, value):
    """Return old/new exact commands and expected readback values or refuse."""
    if not display or not P.CONNECTOR.fullmatch(name) or display.get('backend') not in BACKENDS:
        return None
    backend = display['backend']
    if kind == 'rotation':
        old = orientation(display.get('transform'))
        if old is None or type(value) is not int or value not in (0, 90, -90, 180, -180):
            return None
        new = value % 360
        def arg(v):
            return ({0:'normal',90:'left',180:'inverted',270:'right'}[v]
                    if backend in ('XRandR','KScreen') else ('normal' if v == 0 else str(v)))
        if backend == 'Niri':
            command = lambda v: ['niri','msg','output',name,'transform',arg(v)]
        elif backend == 'wlr-randr':
            command = lambda v: ['wlr-randr','--output',name,'--transform',arg(v)]
        elif backend == 'XRandR':
            command = lambda v: ['xrandr','--output',name,'--rotate',arg(v)]
        else:
            if '.' in name:
                return None
            command = lambda v: ['kscreen-doctor',f'output.{name}.rotation.{arg(v)}']
    elif kind == 'mode':
        modes = display.get('modes') or []
        old = display.get('currentMode')
        new = value
        def mode(v):
            return next((m for m in modes if m['id'] == v), None)
        if not isinstance(new, str) or not mode(old) or not mode(new):
            return None
        if backend == 'Niri':
            command = lambda v: ['niri','msg','output',name,'mode',mode_arg(mode(v))]
        elif backend == 'wlr-randr':
            command = lambda v: ['wlr-randr','--output',name,'--mode',mode_arg(mode(v))+'Hz']
        elif backend == 'KScreen':
            if '.' in name or not all(re.fullmatch(r'[A-Za-z0-9_-]{1,64}',mode(v).get('nativeId','')) for v in (old,new)):
                return None
            command = lambda v: ['kscreen-doctor',f"output.{name}.mode.{mode(v)['nativeId']}"]
        else:
            command = lambda v: ['xrandr','--output',name,'--mode',f"{mode(v)['width']}x{mode(v)['height']}",
                                 '--rate',f"{mode(v)['refreshMilliHz']/1000:.3f}"]
    elif kind == 'scale':
        old = P.number(display.get('scale'), 0.1, 16)
        new = P.number(value, 0.5, 4)
        if old is None or new is None or backend == 'XRandR':
            return None
        if backend == 'Niri':
            command = lambda v: ['niri','msg','output',name,'scale',str(v)]
        elif backend == 'wlr-randr':
            command = lambda v: ['wlr-randr','--output',name,'--scale',str(v)]
        else:
            if '.' in name:
                return None
            command = lambda v: ['kscreen-doctor',f'output.{name}.scale.{v}']
    elif kind == 'vrr' and backend == 'Niri':
        old = display.get('vrrEnabled')
        new = value
        if display.get('vrrSupported') is not True or type(old) is not bool or type(new) is not bool:
            return None
        command = lambda v: ['niri','msg','output',name,'vrr','on' if v else 'off']
    else:
        return None
    return old, new, command(old), command(new)


def current_display(display, kind):
    if not display:
        return None
    return {'rotation': orientation(display.get('transform')), 'mode': display.get('currentMode'),
            'scale': display.get('scale'), 'vrr': display.get('vrrEnabled')}.get(kind)


def vcp_commands(target, code, value):
    ddc = target.get('ddc')
    if not ddc or code not in SAFE_VCP or not P.model_matches(ddc.get('model')) or ddc.get('serial') != target.get('serial'):
        return None
    feature = next((f for f in ddc.get('features',[]) if f['code'] == code and f.get('declared')), None)
    if not feature:
        return None
    old = feature.get('current')
    if feature.get('kind') == 'continuous':
        if type(value) is not int or type(old) is not int or not 0 <= value <= feature.get('maximum',-1):
            return None
        encode = str
    elif feature.get('kind') == 'choice':
        if not isinstance(value, str) or value not in feature.get('choices',[]) or old not in feature.get('choices',[]):
            return None
        encode = lambda v: '0x'+v
    else:
        return None
    selector = ['ddcutil','--model='+ddc['model'],'--sn='+ddc['serial']]
    command = lambda v: selector + ['setvcp',code,encode(v)]
    return old, value, command(old), command(value)


def matches(actual, expected, kind):
    if kind == 'scale':
        return type(actual) in (int,float) and abs(actual-expected) <= 0.02
    return type(actual) is type(expected) and actual == expected


def transaction(request, snapshot, run, emit, confirm):
    """No write before fresh identity and capability checked. Roll back on
    unconfirmed or failed verification, but never to a different display."""
    kind = request.get('kind')
    value = request.get('value')
    code = request.get('code')
    if kind not in ('rotation','mode','scale','vrr','vcp') or not isinstance(request.get('name'),str):
        return 'refused'
    target = identity(snapshot(kind == 'vcp'), request)
    if not target:
        return 'refused'
    display = target.get('display')
    if kind != 'vcp' and display and display.get('backend') != request.get('backend'):
        return 'refused'
    plan = vcp_commands(target,code,value) if kind == 'vcp' and isinstance(code,str) else display_commands(display,target['name'],kind,value)
    if not plan:
        return 'refused'
    old, new, undo, apply = plan
    if matches(old,new,kind):
        return 'unchanged'

    def read_current():
        live = identity(snapshot(kind == 'vcp'),request)
        if not live:
            return None, False
        if kind == 'vcp':
            ddc = live.get('ddc') or {}
            if ddc.get('serial') != request['serial'] or ddc.get('connector') != target['ddc'].get('connector'):
                return None, False
            feature = next((f for f in ddc.get('features',[]) if f['code'] == code),None)
            return (feature.get('current') if feature else None), bool(feature)
        state = live.get('display')
        if not state or state.get('backend') != request.get('backend'):
            return None, False
        return current_display(state,kind), True

    keep = False
    outcome = 'rollback_failed'
    try:
        # Even a timeout can leave the hardware changed: verify before deciding.
        status, _ = run(apply, 12)
        actual, valid = read_current()
        if status == 'ok' and valid and matches(actual,new,kind):
            emit('confirm')
            keep = confirm()
            if keep:
                return 'applied'
    except (InterruptedError, KeyboardInterrupt):
        pass
    finally:
        if not keep:
            # Do not undo a change made externally or target a reused connector.
            try:
                emit('restoring')
                actual, valid = read_current()
                if not valid:
                    outcome = 'rollback_failed'
                elif matches(actual,old,kind):
                    outcome = 'rolled_back'
                elif not matches(actual,new,kind):
                    outcome = 'rollback_failed'
                else:
                    status, _ = run(undo,12)
                    actual, valid = read_current()
                    outcome = 'rolled_back' if status == 'ok' and valid and matches(actual,old,kind) else 'rollback_failed'
            except (InterruptedError, KeyboardInterrupt):
                outcome = 'rollback_failed'
    return outcome


def emit(state):
    print(json.dumps({'state':state}, separators=(',',':')), flush=True)


def confirm():
    readable, _, _ = select.select([sys.stdin],[],[],CONFIRM_SECONDS)
    return bool(readable and sys.stdin.readline().strip() == 'keep')


def interrupt(_sig, _frame):
    raise InterruptedError()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--request', required=True)
    args = parser.parse_args()
    signal.signal(signal.SIGTERM, interrupt)
    signal.signal(signal.SIGINT, interrupt)
    try:
        req = json.loads(args.request)
        if not isinstance(req,dict):
            raise ValueError()
        emit(transaction(req, lambda features: P.probe(read_features=features), P.read_command, emit, confirm))
    except (ValueError,TypeError,KeyError,InterruptedError):
        emit('refused')
