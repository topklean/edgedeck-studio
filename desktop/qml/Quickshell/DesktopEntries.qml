pragma Singleton
import QtQml

QtObject {
    function byId(id) {
        if (!id || typeof id !== "string") return null
        return { id: id, icon: id }
    }
}
