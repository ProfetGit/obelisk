from PyQt6.QtCore import QSize
from PyQt6.QtGui import QIcon, QImage
from PyQt6.QtQuick import QQuickImageProvider


class IconProvider(QQuickImageProvider):
    def __init__(self):
        super().__init__(QQuickImageProvider.ImageType.Image)

    def requestImage(self, id, requestedSize):
        names = id.split("?")[0].split(",")
        s = max(16, requestedSize.width() if requestedSize.width() > 0 else 64)
        icon = None
        for n in names:
            if n and QIcon.hasThemeIcon(n):
                icon = QIcon.fromTheme(n)
                break
        if icon is None:
            icon = QIcon.fromTheme("text-x-generic")
        if icon.isNull():
            img = QImage(s, s, QImage.Format.Format_ARGB32_Premultiplied)
            img.fill(0)
            return img, QSize(s, s)
        pm = icon.pixmap(QSize(s, s))
        img = pm.toImage()
        return img, img.size()
