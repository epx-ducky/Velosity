#!/bin/sh
# quiet_test.sh <Sekunden> <Test> [Argumente]: ein Testlauf ohne Fenster und immer stumm, nie zwei zugleich, mit Zeitlimit.
# Nach tools/stop_all.sh startet nichts mehr, bis tools/stop_all.sh --frei gelaufen ist.
cd "$(dirname "$0")/.." || exit 1
case "$1" in ''|*[!0-9]*) echo "Aufruf: $0 <Sekunden, höchstens 600> <Test> [Argumente]" >&2; exit 2;; esac
[ -n "$2" ] && [ "$1" -ge 1 ] && [ "$1" -le 600 ] || { echo "Aufruf: $0 <Sekunden, höchstens 600> <Test> [Argumente]" >&2; exit 2; }
for a in "$@"; do case "$a" in --audio-driver*) echo "Echter Ton ist hier nicht erlaubt" >&2; exit 2;; esac; done
n=$1; t=$2; shift 2
exec perl - "$(git rev-parse --git-common-dir)/velosity-test" "$n" sh tools/run.sh --headless --audio-driver Dummy --xr-mode off -- --novr --day "--test=$t" "$@" <<'P'
use strict; use warnings; use Fcntl ':flock'; use IO::Handle; use POSIX ();
my ($base, $limit, @cmd) = @ARGV;
$^F = 20; # der Testlauf erbt die Sperre: sie hält, solange noch irgendetwas davon lebt
open(my $lock, '+>>', "$base.lock") or die "Sperrdatei: $!\n";
flock($lock, LOCK_EX | LOCK_NB) or do { print STDERR "Es läuft schon ein Test\n"; exit 3 };
truncate($lock, 0);
if (-e "$base.stop") { print STDERR "Tests sind gestoppt, erst tools/stop_all.sh --frei\n"; exit 4 }
my $pid; my $why = 0;
sub finish { my $c = shift; kill 'TERM', -$pid; select(undef, undef, undef, 1.0); kill 'KILL', -$pid; waitpid($pid, 0); exit $c }
$SIG{$_} = sub { $why = 130 } for qw(INT TERM HUP);
$pid = fork() // die "fork: $!\n";
if (!$pid) { $SIG{$_} = 'DEFAULT' for qw(INT TERM HUP); POSIX::setpgid(0, 0); open(STDIN, '<', '/dev/null'); exec @cmd or POSIX::_exit(127) }
POSIX::setpgid($pid, $pid); print $lock "$pid\n"; $lock->flush;
my $end = time + $limit;
while (1) {
	finish(130) if $why;
	my $got = waitpid($pid, POSIX::WNOHANG());
	if ($got == $pid) { my $code = $?; kill 'KILL', -$pid; exit($code & 127 ? 128 + ($code & 127) : $code >> 8) }
	if (time >= $end) { print STDERR "Zeitlimit $limit s erreicht\n"; finish(124) }
	select(undef, undef, undef, 0.1);
}
P
