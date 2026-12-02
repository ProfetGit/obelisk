#!/usr/bin/env python3
"""A pretend music player for the showcase session: one MPRIS player with an
invented track and generated cover art, playing and keeping time.
    fakeplayer.py <cover.png> [title] [artist] [album] [length-seconds]"""
import sys
import time

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

ROOT = "org.mpris.MediaPlayer2"
PLAYER = ROOT + ".Player"
PROPS = "org.freedesktop.DBus.Properties"


class Player(dbus.service.Object):
    def __init__(self, bus, art, title, artist, album, length):
        super().__init__(bus, "/org/mpris/MediaPlayer2")
        self.meta = dbus.Dictionary({
            "mpris:trackid": dbus.ObjectPath("/org/obelisk/demo/track/1"),
            "mpris:length": dbus.Int64(int(length * 1e6)),
            "mpris:artUrl": "file://" + art,
            "xesam:title": title,
            "xesam:artist": dbus.Array([artist], signature="s"),
            "xesam:album": album,
        }, signature="sv")
        self.length = length
        self.offset = 38.0
        self.started = time.monotonic()
        self.playing = True

    def position(self):
        p = self.offset + (time.monotonic() - self.started if self.playing else 0)
        return dbus.Int64(int(min(p, self.length) * 1e6))

    def props(self, iface):
        if iface == ROOT:
            return {"CanQuit": False, "CanRaise": False, "HasTrackList": False,
                    "Identity": "Music", "DesktopEntry": "",
                    "SupportedUriSchemes": dbus.Array([], signature="s"),
                    "SupportedMimeTypes": dbus.Array([], signature="s")}
        return {"PlaybackStatus": "Playing" if self.playing else "Paused",
                "LoopStatus": "None", "Rate": 1.0, "Shuffle": False,
                "Metadata": self.meta, "Volume": 0.8, "Position": self.position(),
                "MinimumRate": 1.0, "MaximumRate": 1.0,
                "CanGoNext": True, "CanGoPrevious": True, "CanPlay": True,
                "CanPause": True, "CanSeek": True, "CanControl": True}

    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, iface, name):
        return self.props(iface)[name]

    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, iface):
        return self.props(iface)

    @dbus.service.method(PROPS, in_signature="ssv")
    def Set(self, iface, name, value):
        pass

    @dbus.service.signal(PROPS, signature="sa{sv}as")
    def PropertiesChanged(self, iface, changed, invalidated):
        pass

    def _set_playing(self, on):
        if on == self.playing:
            return
        self.offset = self.position() / 1e6
        self.started = time.monotonic()
        self.playing = on
        self.PropertiesChanged(PLAYER, {"PlaybackStatus": "Playing" if on else "Paused"}, [])

    @dbus.service.method(PLAYER)
    def PlayPause(self):
        self._set_playing(not self.playing)

    @dbus.service.method(PLAYER)
    def Play(self):
        self._set_playing(True)

    @dbus.service.method(PLAYER)
    def Pause(self):
        self._set_playing(False)

    @dbus.service.method(PLAYER)
    def Stop(self):
        self._set_playing(False)

    @dbus.service.method(PLAYER)
    def Next(self):
        pass

    @dbus.service.method(PLAYER)
    def Previous(self):
        pass

    @dbus.service.method(PLAYER, in_signature="x")
    def Seek(self, offset):
        pass

    @dbus.service.method(PLAYER, in_signature="ox")
    def SetPosition(self, track, pos):
        pass

    @dbus.service.method(ROOT)
    def Raise(self):
        pass

    @dbus.service.method(ROOT)
    def Quit(self):
        pass


def main():
    a = sys.argv[1:]
    art = a[0]
    title = a[1] if len(a) > 1 else "Glass Harbor"
    artist = a[2] if len(a) > 2 else "Lumen Fields"
    album = a[3] if len(a) > 3 else "Low Tide Hours"
    length = float(a[4]) if len(a) > 4 else 241.0
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    name = dbus.service.BusName(ROOT + ".obeliskdemo", bus)
    Player(bus, art, title, artist, album, length)
    GLib.MainLoop().run()


if __name__ == "__main__":
    main()
