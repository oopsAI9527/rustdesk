FROM ubuntu:24.04
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      xvfb openbox dbus-x11 x11-xserver-utils procps python3 iproute2 ca-certificates && rm -rf /var/lib/apt/lists/*
COPY rustdesk.deb /tmp/rustdesk.deb
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y /tmp/rustdesk.deb \
    && rm -rf /var/lib/apt/lists/* /tmp/rustdesk.deb
COPY loginctl /usr/bin/loginctl
RUN chmod 755 /usr/bin/loginctl
