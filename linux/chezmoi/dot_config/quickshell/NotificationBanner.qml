import QtQuick

NotificationCard {
    id: bannerCard
    banner: true
    signal hideRequested()
    onDismissRequested: hideRequested()
    onActionRequested: action => {
        action.invoke();
        bannerCard.hideRequested();
    }
}
