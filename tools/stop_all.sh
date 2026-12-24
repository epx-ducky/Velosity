#!/bin/sh
# stop_all.sh: beendet in unter 5 Sekunden, was über tools/quiet_test.sh läuft, und sperrt neue Tests (auch aus Schleifen). stop_all.sh --frei hebt die Sperre auf.
# Fasst nur die eigene Prozessgruppe an, nie ein von Hand gestartetes Spiel.
cd "$(dirname "$0")/.." || exit 1
base="$(git rev-parse --git-common-dir)/velosity-test"
if [ "$1" = "--frei" ]; then rm -f "$base.stop"; echo "Tests wieder erlaubt"; exit 0; fi
: > "$base.stop" || exit 1
exec perl - "$base" <<'P'
use strict; use warnings; use Fcntl ':flock';
my $base = shift; my $group = 0;
open(my $lock, '+>>', "$base.lock") or die "Sperrdatei: $!\n";
for my $i (0 .. 39) { # höchstens 4 s
	if (flock($lock, LOCK_EX | LOCK_NB)) { print $group ? "Test beendet\n" : "Es lief kein Test\n"; exit 0 } # Sperre frei: nichts lebt mehr
	if (!$group) { seek($lock, 0, 0); my $l = <$lock>; $group = $1 if defined $l && $l =~ /^(\d+)$/ && $1 > 1 }
	kill($i < 15 ? 'TERM' : 'KILL', -$group) if $group;
	select(undef, undef, undef, 0.1);
}
print STDERR "Läuft noch: Prozessgruppe $group\n"; exit 1;
P
