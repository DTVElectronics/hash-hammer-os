// SPDX-License-Identifier: GPL-3.0-only
/*
 * hh-button: the button on the case (header pin 13 to 3.3 V).
 *
 *   hold  5 s, let go   restart
 *   hold 20 s, let go   factory reset
 *   hold 30 s or more   nothing
 *
 * It acts only when the button is let go: a stuck button or a short circuit never
 * erases a miner. For the same reason a button that is down when this starts counts
 * only after it was let go once.
 *
 *   hh-button DEVICE STATE-FILE ACTION
 *
 * DEVICE gives input events, ACTION is run as "ACTION restart" or "ACTION reset".
 * STATE-FILE is for the front panel, which shows the countdown:
 *
 *   held since_ms=<CLOCK_MONOTONIC> restart_ms=5000 reset_ms=20000 cancel_ms=30000
 *   restart
 *   reset
 *
 * and is not there while nobody touches the button.
 */
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

enum { RESTART_MS = 5000, RESET_MS = 20000, CANCEL_MS = 30000 };

static const char *state_file, *action;

static void write_state(const char *text)
{
	char tmp[256];
	FILE *f;

	if (!text) {
		unlink(state_file);
		return;
	}
	snprintf(tmp, sizeof(tmp), "%s.new", state_file);
	f = fopen(tmp, "w");
	if (!f || fprintf(f, "%s\n", text) < 0 || fclose(f) || rename(tmp, state_file))
		fprintf(stderr, "cannot write %s: %s\n", state_file, strerror(errno));
}

/* What letting go after this time means. */
static const char *meaning(long long ms)
{
	if (ms < RESTART_MS || ms >= CANCEL_MS)
		return NULL;
	return ms < RESET_MS ? "restart" : "reset";
}

/* Comes back only when it did not work. */
static void run(const char *what)
{
	int status = -1;
	pid_t pid;

	write_state(what);
	pid = fork();
	if (pid == 0) {
		execl(action, action, what, (char *)NULL);
		_exit(127);
	}
	if (pid > 0)
		waitpid(pid, &status, 0);
	if (status == 0)
		for (;;)	/* the miner goes down now; no more presses */
			pause();
	fprintf(stderr, "%s did not work (%d)\n", what, status);
	write_state(NULL);
}

/* 1 down, 0 up, -1 not known. */
static int level(int fd)
{
	unsigned char keys[KEY_MAX / 8 + 1];
	size_t i;

	memset(keys, 0, sizeof(keys));
	if (ioctl(fd, EVIOCGKEY(sizeof(keys)), keys) < 0)
		return -1;
	for (i = 0; i < sizeof(keys); i++)
		if (keys[i])
			return 1;
	return 0;
}

int main(int argc, char **argv)
{
	int clock = CLOCK_MONOTONIC, dropped = 0, fd;
	long long since = -1;	/* -1: not held, or not from the beginning */
	struct input_event e;
	ssize_t n;

	if (argc != 4) {
		fprintf(stderr, "usage: hh-button DEVICE STATE-FILE ACTION\n");
		return 2;
	}
	state_file = argv[2];
	action = argv[3];
	setvbuf(stdout, NULL, _IOLBF, 0);

	fd = open(argv[1], O_RDONLY | O_CLOEXEC);
	if (fd < 0) {
		fprintf(stderr, "%s: %s\n", argv[1], strerror(errno));
		return 1;
	}
	/* The times are compared with each other and with the clock of the panel. */
	if (ioctl(fd, EVIOCSCLOCKID, &clock) < 0 && errno != ENOTTY) {
		fprintf(stderr, "no monotonic times: %s\n", strerror(errno));
		return 1;
	}
	write_state(NULL);
	if (level(fd) == 1)
		printf("the button is down already: it counts once it was let go\n");

	while ((n = read(fd, &e, sizeof(e))) == sizeof(e)) {
		long long ms = e.input_event_sec * 1000LL + e.input_event_usec / 1000;

		if (e.type == EV_SYN && e.code == SYN_DROPPED) {
			/* Events are missing: how long it was held is not known. */
			dropped = 1;
			since = -1;
			write_state(NULL);
			continue;
		}
		if (dropped) {
			dropped = e.type != EV_SYN;
			continue;
		}
		if (e.type != EV_KEY)
			continue;
		if (e.value == 1) {
			char text[128];

			since = ms;
			snprintf(text, sizeof(text),
				 "held since_ms=%lld restart_ms=%d reset_ms=%d cancel_ms=%d",
				 since, RESTART_MS, RESET_MS, CANCEL_MS);
			write_state(text);
		} else if (e.value == 0) {
			const char *what = since < 0 ? NULL : meaning(ms - since);

			if (since >= 0 && ms - since >= 1000)
				printf("held for %lld.%lld s: %s\n", (ms - since) / 1000,
				       (ms - since) % 1000 / 100, what ? what : "nothing");
			since = -1;
			if (what)
				run(what);
			else
				write_state(NULL);
		}
	}
	write_state(NULL);
	if (n < 0)
		fprintf(stderr, "%s: %s\n", argv[1], strerror(errno));
	return n < 0;
}
