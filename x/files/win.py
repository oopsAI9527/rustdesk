import hashlib, os, subprocess, sys, time
import zstandard, act, message_pb2 as pb
c = act.C(); c.log_in(); print('  login', c.info.version, [(d.x, d.y, d.width, d.height) for d in c.info.displays], c.hold(3))
c.send(pb.Message(misc=pb.Misc(option=pb.OptionMessage(disable_clipboard=pb.OptionMessage.No)))); c.hold(1)
def ps(s): return subprocess.run(['powershell', '-NoProfile', '-STA', '-Command', s], capture_output=True, text=True).stdout.strip()
def shot(n): ps("Add-Type -AssemblyName System.Windows.Forms,System.Drawing; $b=New-Object Drawing.Bitmap 1024,768; [Drawing.Graphics]::FromImage($b).CopyFromScreen(0,0,0,0,$b.Size); $b.Save('%s\\%s.png')" % (os.environ['OUT'], n))
ps("Set-Clipboard -Value 'before'"); c.hold(3); c.clips.clear()
for name, exe in (('chrome', r'C:\Program Files\Google\Chrome\Application\chrome.exe'), ('edge', r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'), ('firefox', r'C:\Program Files\Mozilla Firefox\firefox.exe')):
    if not os.path.exists(exe): print('no', exe); continue
    page = 'file:///' + os.path.abspath('i.html').replace('\\', '/')
    p = subprocess.Popen([exe] + (['-new-window', page] if name == 'firefox' else ['--no-first-run', '--no-default-browser-check', '--start-maximized', '--user-data-dir=C:\\t\\' + name, page])); c.hold(14)
    c.click(400, 400); c.hold(1); c.click(400, 400, 2); c.hold(2); shot(name + '-menu'); c.key(chr=ord('y')); c.hold(5); shot(name + '-after')
    print(name, 'formats on the host:', ps("Add-Type -AssemblyName System.Windows.Forms; [Windows.Forms.Clipboard]::GetDataObject().GetFormats() -join ', '; $i=[Windows.Forms.Clipboard]::GetImage(); if($i){\"image $($i.Width)x$($i.Height)\"}"))
    for x in c.clips:
        d = zstandard.ZstdDecompressor().decompressobj().decompress(x.content) if x.compress else x.content
        print('   sent to the controlling side: format', pb.ClipboardFormat.Name(x.format), len(d), 'bytes', (x.width, x.height), d[:8] if x.format in (21, 22) else ''); open(os.path.join(os.environ['OUT'], '%s-%s.bin' % (name, pb.ClipboardFormat.Name(x.format))), 'wb').write(d)
    c.clips.clear(); subprocess.run(['taskkill', '/F', '/T', '/PID', str(p.pid)], capture_output=True); c.hold(2)
c.close()
