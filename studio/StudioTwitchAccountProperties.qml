import QtQuick
import QtQuick.Layouts
import "../core/Layout.js" as LayoutLogic

StudioFold {
    id: panel
    required property var win
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    readonly property bool editable: !!win.selected && LayoutLogic.isTwitchWidget(win.selected.kind) && win.store.ready
    readonly property var accountService: win && win.service ? win.service.twitchAccount : null
    readonly property var accounts: {
        if (accountService && accountService.revision !== undefined) accountService.revision
        if (!accountService) return []
        if (Array.isArray(accountService.accounts)) return accountService.accounts
        if (accountService.info && accountService.info.connected && accountService.info.user_id)
            return [accountService.info]
        return []
    }
    readonly property string storedAccountId: {
        win.store.revision
        return win.selected && LayoutLogic.isTwitchWidget(win.selected.kind) && typeof win.selected.twitchAccountId === "string"
            ? win.selected.twitchAccountId : ""
    }
    readonly property bool orphanedAccount: storedAccountId.length > 0 && !accounts.some(a => a && a.user_id === storedAccountId)
    readonly property string effectiveAccountId: {
        if (storedAccountId.length > 0 && !orphanedAccount) return storedAccountId
        if (storedAccountId.length === 0 && accounts.length === 1 && accounts[0] && accounts[0].user_id)
            return accounts[0].user_id
        return ""
    }
    readonly property var effectiveAccount: {
        if (!effectiveAccountId) return null
        return accounts.find(a => a && a.user_id === effectiveAccountId) || null
    }
    readonly property var optionEntries: {
        if (accounts.length === 0) {
            return [{ id: "", label: panel.tr("studio.twitchAccountProps.noneOption", null, "Aucun compte Twitch configuré") }]
        }
        if (accounts.length === 1) {
            const only = accounts[0]
            const onlyLabel = "@" + (only.login || only.user_id)
                + (only.connected
                    ? panel.tr("studio.twitchAccountProps.defaultSuffix", null, " (par défaut)")
                    : panel.tr("studio.twitchAccountProps.renewDefaultSuffix", null, " (à renouveler · défaut)"))
            if (orphanedAccount) {
                return [
                    { id: storedAccountId, label: panel.tr("studio.twitchAccountProps.missingAccount", { id: storedAccountId }, "Compte introuvable (" + storedAccountId + ")") },
                    { id: only.user_id, label: onlyLabel }
                ]
            }
            return [{ id: only.user_id, label: onlyLabel }]
        }
        const list = accounts.map(a => ({
            id: a.user_id,
            label: "@" + (a.login || a.user_id) + (a.connected ? "" : panel.tr("studio.twitchAccountProps.renewSuffix", null, " (à renouveler)"))
        }))
        if (storedAccountId.length === 0)
            return [{ id: "", label: panel.tr("studio.twitchAccountProps.selectPrompt", null, "Sélectionner un compte Twitch…") }].concat(list)
        if (orphanedAccount)
            return [{ id: storedAccountId, label: panel.tr("studio.twitchAccountProps.disconnectedAccount", { id: storedAccountId }, "Compte déconnecté (" + storedAccountId + ")") }].concat(list)
        return list
    }
    readonly property int selectedOptionIndex: {
        const target = orphanedAccount ? storedAccountId : effectiveAccountId
        const idx = optionEntries.findIndex(entry => entry.id === target)
        return idx >= 0 ? idx : 0
    }
    title: panel.tr("studio.twitchAccountProps.fold", null, "Compte Twitch")
    enabled: editable

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.twitchAccountProps.label", null, "Compte affilié à ce widget") }
    StudioComboBox {
        id: accountSelector
        objectName: "twitchAccountSelector"
        Layout.fillWidth: true
        popupZoom: panel.win && Number.isFinite(panel.win.uiScale) ? panel.win.uiScale : 1
        enabled: panel.editable && panel.accounts.length > 0
        model: panel.optionEntries.map(entry => entry.label)
        Binding {
            target: accountSelector
            property: "currentIndex"
            value: panel.selectedOptionIndex
        }
        onActivated: index => {
            if (!panel.editable || index < 0 || index >= panel.optionEntries.length) return
            const chosen = panel.optionEntries[index]
            if (!chosen || !chosen.id || (chosen.id === panel.storedAccountId && panel.orphanedAccount)) return
            panel.win.store.setOption(panel.win.selected.wid, "twitchAccountId", chosen.id)
        }
    }
    StudioSmallText {
        objectName: "twitchAccountHint"
        theme: panel.editorColors
        text: {
            if (panel.accounts.length === 0)
                return panel.tr("studio.twitchAccountProps.hintNone", null, "Aucun compte Twitch connecté. Ajoute un compte dans Comptes → Twitch.")
            if (panel.orphanedAccount)
                return panel.tr("studio.twitchAccountProps.hintOrphaned", null, "Le compte précédemment associé n’est plus connecté. Sélectionne un compte actif ci-dessus.")
            if (!panel.effectiveAccount)
                return panel.tr("studio.twitchAccountProps.hintMulti", null, "Plusieurs comptes Twitch sont configurés. Choisis celui utilisé par ce widget.")
            const perms = []
            if (panel.effectiveAccount.read) perms.push(panel.tr("studio.twitchAccountProps.permChat", null, "chat"))
            if (panel.effectiveAccount.write) perms.push(panel.tr("studio.twitchAccountProps.permWrite", null, "écriture"))
            if (panel.effectiveAccount.follows) perms.push(panel.tr("studio.twitchAccountProps.permFollows", null, "suivis"))
            const suffix = perms.length ? " (" + perms.join(", ") + ")" : panel.tr("studio.twitchAccountProps.permsIncomplete", null, " (autorisations à compléter)")
            if (panel.accounts.length === 1)
                return panel.tr("studio.twitchAccountProps.hintSingle", { login: panel.effectiveAccount.login, suffix: suffix }, "Compte unique sélectionné par défaut : @" + panel.effectiveAccount.login + suffix + ". Favoris gérés dans Comptes → Twitch.")
            return panel.tr("studio.twitchAccountProps.hintLinked", { login: panel.effectiveAccount.login, suffix: suffix }, "Compte affilié : @" + panel.effectiveAccount.login + suffix + ". Favoris gérés dans Comptes → Twitch.")
        }
    }
}
