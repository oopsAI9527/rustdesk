import sys
# xorg.py <screens> <xinerama 0|1>
n, x = int(sys.argv[1]), sys.argv[2]
o = 'Section "ServerFlags"\n Option "AutoAddDevices" "false"\n Option "AutoAddGPU" "false"\n Option "DontVTSwitch" "true"\nEndSection\n'
o += 'Section "ServerLayout"\n Identifier "L"\n Option "Xinerama" "%s"\n' % x + ''.join(' Screen %d "S%d" %d 0\n' % (i, i, i * 1280) for i in range(n)) + 'EndSection\n'
for i in range(n):
    o += 'Section "Device"\n Identifier "D%d"\n Driver "dummy"\n VideoRam 256000\nEndSection\nSection "Monitor"\n Identifier "M%d"\n HorizSync 5-1000\n VertRefresh 5-200\nEndSection\n' % (i, i)
    o += 'Section "Screen"\n Identifier "S%d"\n Device "D%d"\n Monitor "M%d"\n DefaultDepth 24\n SubSection "Display"\n  Depth 24\n  Modes "1280x800" "1024x768"\n  Virtual 1280 800\n EndSubSection\nEndSection\n' % (i, i, i)
print(o)
