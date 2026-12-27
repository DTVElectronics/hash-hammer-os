# No clock keeps running without power. Until the time server answers, the time
# starts here (or at the last time the miner knew). oe-core takes systemd's own
# release date; that is months old, and TLS certificates made later would be
# refused.
PACKAGECONFIG[set-time-epoch] = "-Dtime-epoch=${HH_CLOCK_START},-Dtime-epoch=0"
