import sys, act, message_pb2 as pb
tag = sys.argv[1]
for n in range(1, 4):
    c = act.C(); orig = None
    try:
        # like log_in, with audio on
        c.log_in()
    except Exception as e: print('  connection', n, 'LOGIN FAILED', repr(e), c.end); continue
    c.send(pb.Message(misc=pb.Misc(option=pb.OptionMessage(disable_audio=pb.OptionMessage.No))))
    r = c.hold(12 if n == 1 else 6); print('  connection', n, 'frames', c.frames, 'audio frames', c.audio, 'ended:', r)
    if not r and n == 1:
        c.send(pb.Message(misc=pb.Misc(chat_message=pb.ChatMessage(text='chat-from-controller')))); c.hold(3)
        for s in (0, 10, 20):
            print('  connection manager windows:', repr(act.box("xwininfo -root -tree | grep -iE 'rustdesk' | grep -vE ' 1x1| 10x10' | cut -c1-150").strip())); c.pic('%s-n%d-%d' % (tag, n, s)); c.hold(10)
    print('  processes', act.box("pgrep -af 'rustdesk' | grep -vE 'pgrep|bash' | cut -c1-90").split('\n')); c.close(); act.time.sleep(3)
