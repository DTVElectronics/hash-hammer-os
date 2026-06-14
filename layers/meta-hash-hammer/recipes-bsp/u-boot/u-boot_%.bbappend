# meta-rockchip pins u-boot to a commit on Kwiboo's rk3xxx-2024.07 branch that
# was later rebased away; the commit (8cdf606e) now survives only as the tag
# rk3xxx-2024.07-wip-8cdf606 and is no longer reachable from the branch, so
# do_fetch fails with "Unable to find revision ... in branch rk3xxx-2024.07".
#
# Repoint to the current tip of that same branch. meta-hash-hammer has higher
# BBFILE_PRIORITY than meta-rockchip, so this override is applied last.
# rk3xxx-2024.07 tip as of 2026-06-14:
SRCREV:radxa-zero-3 = "2e2ae1fb69a25217640bfe2fb9abaf9f4fbacead"
