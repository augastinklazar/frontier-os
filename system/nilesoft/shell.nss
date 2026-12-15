// FrontierOS — Wheeler, Rawson & Co. Context Menu Configuration (Windows 11 26H2)
// Shift + Right-Click restores hidden Windows legacy entries when needed.

settings
{
    priority = 1
    exclude.where = !process.is_explorer
    showdelay = 120
    tip.enabled = true
    tip.width = 280
    tip.opacity = 95
    tip.radius = 2
    tip.padding = [8, 6]
    tip.normal = [#E6D9BE, #11100E]
    tip.primary = [#C89F5D, #1D1A17]
}

import 'theme.nss'

// 1. Declutter noisy default Windows 11 bloat (reveal when holding Shift)
modify(where=this.id==id.give_access_to vis=if(key.shift(), vis.normal, vis.remove))
modify(where=this.id==id.restore_previous_versions vis=if(key.shift(), vis.normal, vis.remove))
modify(where=this.id==id.include_in_library vis=if(key.shift(), vis.normal, vis.remove))
modify(where=this.id==id.cast_to_device vis=if(key.shift(), vis.normal, vis.remove))
modify(where=this.id==id.share vis=if(key.shift(), vis.normal, vis.remove))
modify(where=this.id==id.pin_to_start vis=if(key.shift(), vis.normal, vis.remove))
modify(where=this.id==id.pin_to_taskbar vis=if(key.shift(), vis.normal, vis.remove))
modify(where=this.id==id.print vis=if(key.shift(), vis.normal, vis.remove))
modify(where=this.id==id.rotate_left || this.id==id.rotate_right vis=if(key.shift(), vis.normal, vis.remove))
modify(where=this.id==id.set_as_desktop_background vis=if(key.shift(), vis.normal, vis.remove))
modify(where=this.id==id.troubleshoot_compatibility vis=if(key.shift(), vis.normal, vis.remove))
modify(find="Edit with Clipchamp" vis=if(key.shift(), vis.normal, vis.remove))
modify(find="Ask Copilot" vis=if(key.shift(), vis.normal, vis.remove))

// 2. Tint destructive Delete action with Dead Eye Crimson (#B81D24)
modify(where=this.id==id.delete pos='bottom' sep='top' image.color=#B81D24)

// 3. FrontierOS Quick Actions
item(
    type='file|dir|back'
    title='Open in Terminal'
    image=\uE756
    image.color=#C89F5D
    pos='top'
    cmd='wt.exe'
    args='-d "@sel.dir"'
)

item(
    type='file|dir|back'
    title='Copy Path'
    image=\uE8C8
    image.color=#C89F5D
    pos=2
    cmd=io.copy(sel.path)
)

item(
    type='file|dir|back|desktop'
    title='Frontier Ledger'
    image=\uE82D
    image.color=#C89F5D
    pos=3
    sep='bottom'
    cmd='notepad.exe'
    args='"@user.appdata\FrontierOS\frontier-actions.json"'
)

menu(type='back|desktop' title='FrontierOS' image=\uE770 image.color=#C89F5D sep='both')
{
    item(
        title='Launch FrontierShell'
        image=\uE768
        cmd='"@user.profile\OneDrive\Documents\Antigravity_out\frontier OS\apps\frontier-shell\src-tauri\target\release\FrontierShell.exe"'
    )
    item(
        title='Reload Context Menu'
        image=\uE72C
        cmd='shell.exe'
        args='-r'
    )
    item(
        title='Edit Actions Config'
        image=\uE70F
        cmd='notepad.exe'
        args='"@user.appdata\FrontierOS\frontier-actions.json"'
    )
    separator
    item(
        title='Emergency Restore'
        image=\uE7BA
        image.color=#B81D24
        cmd='powershell.exe'
        args='-ExecutionPolicy Bypass -File "@user.profile\OneDrive\Documents\Antigravity_out\frontier OS\system\scripts\99-emergency-restore.ps1"'
    )
}
