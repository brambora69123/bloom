pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What to draw on an app's shape (Bloom's "concept" icons, like Android's themed icons):
//   { kind: "symbol", value: <Material Symbols name> }   common apps and system tools
//   { kind: "brand",  value: <SVG path>, hue }           official monochrome logos (Simple Icons, CC0)
//   { kind: "mono",   value: <1–2 letters> }            everything else: a bold monogram
Singleton {
    id: root

    property var brands: ({})

    // Desktop entry id → Material Symbol. After adding a new symbol here (or below), run
    // scripts/icon-font.py: app icons draw from assets/BloomSymbols.ttf, built from these.
    readonly property var symbols: ({
            "org.kde.dolphin": "folder",
            "org.kde.konsole": "terminal",
            "foot": "terminal",
            "foot-server": "terminal",
            "footclient": "terminal",
            "systemsettings": "settings",
            "kdesystemsettings": "settings",
            "bloom-settings": "local_florist",
            "org.quickshell": "local_florist",   // Bloom's own windows (Settings)
            "quickshell": "local_florist",
            "org.kde.kate": "edit_note",
            "org.kde.kwrite": "edit_note",
            "micro": "edit_note",
            "org.kde.kcalc": "calculate",
            "org.kde.gwenview": "photo_library",
            "org.kde.haruna": "play_circle",
            "org.kde.spectacle": "screenshot_region",
            "org.kde.ark": "folder_zip",
            "peazip": "folder_zip",
            "org.kde.filelight": "donut_large",
            "org.kde.plasma-systemmonitor": "monitoring",
            "btop": "monitoring",
            "lstopo": "memory",
            "org.kde.kinfocenter": "info",
            "org.kde.partitionmanager": "hard_drive",
            "org.kde.kwalletmanager": "wallet",
            "org.kde.kfind": "find_in_page",
            "org.kde.plasma.emojier": "mood",
            "org.kde.kmenuedit": "list_alt",
            "org.kde.kdeconnect.app": "phonelink",
            "org.kde.kdeconnect.nonplasma": "phonelink",
            "org.kde.kdeconnect.sms": "sms",
            "org.kde.k3b": "album",
            "cups": "print",
            "system-config-printer": "print",
            "epson-printer-utility": "print",
            "epsonscan2": "scanner",
            "org.pulseaudio.pavucontrol": "tune",
            "envy24control": "graphic_eq",
            "hdspmixer": "graphic_eq",
            "hdspconf": "graphic_eq",
            "hwmixvolume": "volume_up",
            "hdajackretask": "settings_input_component",
            "com.github.wwmm.easyeffects": "equalizer",
            "btrfs-assistant": "backup",
            "limine-snapper-restore": "settings_backup_restore",
            "octopi": "deployed_code",
            "octopi-repoeditor": "deployed_code",
            "octopi-cachecleaner": "cleaning_services",
            "octopi-notifier": "notifications",
            "cachyos-pi": "deployed_code",
            "com.shellyorg.shelly": "deployed_code",
            "org.cachyos.KernelManager": "memory",
            "org.cachyos.scx-manager": "speed",
            "cachyos-hello": "waving_hand",
            "virt-manager": "computer",
            "remote-viewer": "desktop_windows",
            "scrcpy": "phone_android",
            "scrcpy-console": "phone_android",
            "dev.lizardbyte.app.Sunshine": "cast",
            "abdownloadmanager": "download",
            "com.abdownloadmanager": "download",
            "com.github.tchx84.Flatseal": "shield",
            "renderdoc": "bug_report",
            "ghidra": "bug_report",
            "qdbusviewer": "account_tree",
            "org.gnome.Meld": "difference",
            "io.github.benjamimgois.goverlay": "speed",
            "net.davidotek.pupgui2": "upgrade",
            "com.usebottles.bottles": "wine_bar",
            "org.openrgb.OpenRGB": "lightbulb",
            "mcaselector": "map",
            "mypaint": "brush",
            "fr.handbrake.ghb": "movie",
            "blackmagicraw-player": "movie",
            "blackmagicraw-speedtest": "speed",
            "DaVinciControlPanelsSetup": "tune",
            "qv4l2": "videocam",
            "qvidcap": "videocam",
            "org.prismlauncher.PrismLauncher": "view_in_ar",
            "org.nicotine_plus.Nicotine": "share",
            "chromium": "language",
            "helium": "language"
        })

    // Desktop entry id → Simple Icons slug (see assets/brands.json).
    readonly property var brandIds: ({
            "com.discord.libdiscord": "discord",
            "discord": "discord",
            "equibop": "vencord",
            "steam": "steam",
            "spotify": "spotify",
            "org.telegram.desktop": "telegram",
            "firefox": "firefoxbrowser",
            "google-chrome": "googlechrome",
            "brave-browser": "brave",
            "org.torproject.torbrowser-launcher": "torbrowser",
            "org.torproject.torbrowser-launcher.settings": "torbrowser",
            "com.obsproject.Studio": "obsstudio",
            "blender": "blender",
            "audacity": "audacity",
            "gimp": "gimp",
            "org.kde.krita": "krita",
            "org.inkscape.Inkscape": "inkscape",
            "org.kde.kdenlive": "kdenlive",
            "libreoffice-startcenter": "libreoffice",
            "libreoffice-writer": "libreofficewriter",
            "libreoffice-calc": "libreofficecalc",
            "libreoffice-impress": "libreofficeimpress",
            "libreoffice-draw": "libreofficedraw",
            "libreoffice-base": "libreofficebase",
            "libreoffice-math": "libreofficemath",
            "onlyoffice-desktopeditors": "onlyoffice",
            "vlc": "vlcmediaplayer",
            "mpv": "mpv",
            "org.qbittorrent.qBittorrent": "qbittorrent",
            "com.heroicgameslauncher.hgl": "heroicgameslauncher",
            "net.lutris.Lutris": "lutris",
            "tuxblox-launcher": "roblox",
            "org.vinegarhq.Sober": "roblox",
            "org.vinegarhq.Vinegar": "roblox",
            "tuxblox-roblox-studio": "robloxstudio",
            "android-studio": "androidstudio",
            "idea": "intellijidea",
            "dev.zed.Zed": "zedindustries",
            "vim": "vim",
            "nvim": "neovim",
            "Alacritty": "alacritty",
            "kitty": "kitty",
            "org.wezfurlong.wezterm": "wezterm",
            "io.dbeaver.DBeaver": "dbeaver",
            "nvidia-settings": "nvidia",
            "cmake-gui": "cmake",
            "assistant": "qt",
            "designer": "qt",
            "linguist": "qt",
            "vkcube": "vulkan",
            "vkcubepp": "vulkan",
            "protontricks": "wine",
            "winetricks": "wine",
            "fluffychat": "matrix",
            "in.cinny.Cinny": "matrix",
            "org.kde.neochat": "matrix",
            "im.riot.Riot": "element",
            "com.rtosta.zapzap": "whatsapp",
            "com.rtosta.zapzap.nogpu": "whatsapp",
            "electrum": "bitcoin",
            "org.getmonero.Monero": "monero",
            "org.musicbrainz.Picard": "musicbrainz",
            "DaVinciResolve": "davinciresolve",
            "signal-desktop": "signal",
            "Zoom": "zoom",
            "codium": "vscodium",
            "org.mozilla.Thunderbird": "thunderbird",
            "thunderbird": "thunderbird",
            "bitwarden": "bitwarden",
            "org.keepassxc.KeePassXC": "keepassxc",
            "virtualbox": "virtualbox",
            "obsidian": "obsidian",
            "lmstudio": "lmstudio"
        })

    // Desktop entry id → monogram, where the first letter of the name isn't the best pick.
    readonly property var monograms: ({
            "t3code": "T3",
            "com.t3tools.T3Code": "T3",
            "lmstudio": "LM"
        })

    // Prefix patterns for families of entries.
    readonly property var patterns: [
        [/^libreoffice-/, { brand: "libreoffice" }],
        [/^j(console|shell)-java/, { brand: "openjdk" }],
        [/^bottles-.*Roblox/i, { brand: "roblox" }]
    ]

    // A few categories have one obvious picture; everything else gets a monogram.
    readonly property var categorySymbols: [
        ["WebBrowser", "language"],
        ["TerminalEmulator", "terminal"],
        ["FileManager", "folder"],
        ["Calculator", "calculate"],
        ["Printing", "print"],
        ["Scanning", "scanner"]
    ]

    function brand(slug) {
        const b = brands[slug];
        return b ? { kind: "brand", value: b.d, hue: hueOf(b.hex) } : null;
    }
    function hueOf(hex) {
        const c = Qt.color("#" + hex);
        return c.hslSaturation > 0.25 && c.hslLightness > 0.12 && c.hslLightness < 0.9 ? c.hslHue : -1;
    }
    function monogram(id, name) {
        if (monograms[id])
            return monograms[id];
        const words = (name || id || "?").replace(/[^A-Za-z0-9\u00C0-\u024F ]/g, " ").trim().split(/\s+/);
        return (words[0] || "?").charAt(0).toUpperCase();
    }

    function resolve(entry, fallbackIcon) {
        const id = entry?.id ?? fallbackIcon ?? "";
        if (symbols[id])
            return { kind: "symbol", value: symbols[id], hue: -1 };
        const b = brandIds[id] ? brand(brandIds[id]) : null;
        if (b)
            return b;
        for (const [re, r] of patterns)
            if (re.test(id))
                return brand(r.brand) ?? { kind: "mono", value: monogram(id, entry?.name), hue: -1 };
        const cats = entry?.categories ?? [];
        for (const [cat, sym] of categorySymbols)
            if (cats.indexOf(cat) >= 0)
                return { kind: "symbol", value: sym, hue: -1 };
        return { kind: "mono", value: monogram(id, entry?.name), hue: -1 };
    }

    FileView {
        path: Quickshell.shellDir + "/assets/brands.json"
        onLoaded: root.brands = JSON.parse(text())
    }
}
