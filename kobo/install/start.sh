#!/bin/sh
# Start Kees Personal (KOReader met de eigen app ervoor), voor wie via een plaatje in de bibliotheek start (KFMon).
# Via een tussenstap in plaats van direct: KOReader laat de Kobo anders bij het afsluiten helemaal
# opnieuw opstarten, omdat hij door KFMon is gestart. Nu start alleen het gewone Kobo-scherm weer op.
export KEES_STUDY=1
exec /bin/sh -c '/mnt/onboard/.adds/koreader/koreader.sh; exit $?'
