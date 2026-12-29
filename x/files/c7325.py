import sys, act, time, message_pb2 as pb
# c7325.py <tag> <display>: log in, picture, one line typed into each terminal after a click on it
tag, d = sys.argv[1], sys.argv[2]
c = act.connect()
if c:
    print('  login OK; displays:', [(x.x, x.y, x.width, x.height, x.name) for x in c.info.displays], 'current', c.info.current_display)
    r = c.hold(5); print('  frames in 5 s:', c.frames, 'ended:', r, 'boxes', c.boxes); c.pic(tag + '-d0')
    if not r:
        c.click(300, 200); c.type('left'); c.ret(); c.hold(1); print('  typed at (300,200):', repr(act.box('cat /tmp/typed', d)))
        if len(sys.argv) > 3: c.click(int(sys.argv[3]), 200); c.type('right'); c.ret(); c.hold(1); print('  typed at (%s,200):' % sys.argv[3], repr(act.box('cat /tmp/typed2', d)), 'pointer', act.box('xdotool getmouselocation', d).strip())
        for i in range(1, len(c.info.displays)):
            n = len(c.data); c.send(pb.Message(misc=pb.Misc(switch_display=pb.SwitchDisplay(display=i)))); r = c.hold(5); print('  display', i, 'ended:', r); c.pic(tag + '-d%d' % i, n)
    c.close()
time.sleep(1); print('  server still running:', bool(act.box("pgrep -f 'rustdesk --server'").strip()))
