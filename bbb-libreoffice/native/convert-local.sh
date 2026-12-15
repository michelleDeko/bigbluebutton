#!/bin/bash
set -e
set -u
PATH="/bin/:/usr/bin/"
# Seconds since the script started; bbb-web kills it when the timeout (param 4) runs out
SECONDS=0

# Conversion of office files to PDF with the LibreOffice installed on this machine
# (Debian packages), each run inside a bubblewrap sandbox. This is the drop-in
# replacement for the Docker based convert-local.sh of bbb-libreoffice-docker:
# same parameters, same results, no Docker and no sudo.
#
# The sandbox has no network (all namespaces unshared), sees /usr, the font
# configuration and the conversion directory only, has a private /tmp and dies
# with this script. Memory is capped with an address-space limit.
#
# This script receives these params
# Param 1: Input office file path (e.g. "/tmp/test.odt")
# Param 2: Output pdf file path (e.g. "/tmp/test.pdf")
# Param 3: Output format (pdf default)
# Param 4: Timeout (secs) (optional)
# Param 5: Speaker notes output directory (optional, PDF output only). When set,
#          the same LibreOffice run that creates the PDF also saves the notes
#          of every visible slide as <dir>/slide-N.txt. That run stops early
#          enough to leave time for copying the PDF: notes that take too long
#          are dropped, and the PDF is still delivered

if (( $# == 0 )); then
	echo "Missing parameter 1 (Input office file path)";
	exit 1
elif (( $# == 1 )); then
	echo "Missing parameter 2 (Output pdf file path)";
	exit 1
fi;

# Address space limit for LibreOffice, in KiB (default 3 GiB). LibreOffice reserves
# far more address space than it uses, so this is not a resident memory limit.
SOFFICE_MAX_AS_KB="${SOFFICE_MAX_AS_KB:-3145728}"
if [ -r /etc/default/bbb-libreoffice-native ]; then
	# shellcheck disable=SC1091
	. /etc/default/bbb-libreoffice-native
fi

#Create tmp dir for conversion
mkdir -p "/tmp/bbb-soffice-$(whoami)/"
tempDir="$(mktemp -d -p /tmp/bbb-soffice-$(whoami)/)"
trap 'rm -fr "$tempDir"' EXIT

source="$1"
dest="$2"

#If output format is missing, define PDF
convertTo="${3:-pdf}"
convertToParam=(--convert-to "$convertTo")

#If timeout is missing, define 60
timeoutSecs="${4:-60}"
#Truncate timeout to max 3 digits (as the Docker variant does)
timeoutSecs="${timeoutSecs:0:3}"

#If output is html, include param --writer to avoid blank page
if [ "${1: -5}" == ".html" ]
then
	convertToParam+=(--writer)
fi

#If the speaker notes directory is missing, do not save notes
speakerNotesDest="${5:-}"

# Runs a command in the sandbox, with $tempDir mounted at /data
sandbox() {
	local secs="$1"
	shift
	timeout "${secs}s" prlimit --as=$((SOFFICE_MAX_AS_KB * 1024)) -- \
	bwrap --unshare-all --die-with-parent --new-session \
		--ro-bind /usr /usr \
		--symlink usr/bin /bin --symlink usr/sbin /sbin \
		--symlink usr/lib /lib --symlink usr/lib64 /lib64 \
		--ro-bind /etc/fonts /etc/fonts \
		--ro-bind /etc/ld.so.cache /etc/ld.so.cache \
		--ro-bind-try /etc/libreoffice /etc/libreoffice \
		--ro-bind-try /etc/localtime /etc/localtime \
		--ro-bind-try /etc/alternatives /etc/alternatives \
		--ro-bind-try /var/cache/fontconfig /var/cache/fontconfig \
		--ro-bind /usr/share/bbb-libreoffice/speaker-notes /opt/bbb-speaker-notes \
		--proc /proc --dev /dev --tmpfs /tmp \
		--bind "$tempDir" /data \
		--setenv HOME /tmp --setenv LANG C.UTF-8 --chdir /tmp \
		-- "$@"
}

cp "${source}" "$tempDir/file"
plainTimeoutSecs=$timeoutSecs
notesRun=0
if [ -n "$speakerNotesDest" ] && [ "$convertTo" == "pdf" ]
then
	#The run that writes the PDF gets the whole budget the caller still has, as a conversion
	#without notes would, keeping 2s to copy the PDF and notes. Only reading the notes is
	#time-boxed: it stops at half of the timeout, drops the notes and keeps the PDF
	notesTimeoutSecs=$(( timeoutSecs - SECONDS - 2 ))
	notesDeadlineSecs=$(( timeoutSecs / 2 ))
	notesRun=1
	#A failure here falls back to the plain conversion below
	(( notesTimeoutSecs > 0 )) && sandbox "$notesTimeoutSecs" /bin/sh /opt/bbb-speaker-notes/convert-with-speaker-notes-native.sh "$notesDeadlineSecs" || true
	plainTimeoutSecs=$(( timeoutSecs - SECONDS - 2 ))
fi
#The PDF of the notes run is used whenever it was written, even if reading the notes failed
if [ ! -f "$tempDir/file.$convertTo" ]
then
	rm -rf "$tempDir/speakernotes"
	#Only a notes run that failed early leaves time for the plain conversion; one that used the
	#whole budget ends here, as a conversion without notes that does not fit would
	if (( notesRun == 1 && plainTimeoutSecs < 10 ))
	then
		echo "Not enough time left for the plain conversion"
		exit 1
	fi
	sandbox "$plainTimeoutSecs" /usr/bin/soffice -env:UserInstallation=file:///tmp/ --headless "${convertToParam[@]}" --outdir /data /data/file
fi
cp "$tempDir/file.$convertTo" "${dest}"
#Notes are copied only when every slide was saved; a failure here keeps the PDF
if [ -n "$speakerNotesDest" ] && [ -f "$tempDir/speakernotes/.complete" ]
then
	rm -f "$tempDir/speakernotes/.complete"
	rm -rf "$speakerNotesDest"
	mkdir -p "$speakerNotesDest" && cp -r "$tempDir/speakernotes/." "$speakerNotesDest/" || rm -rf "$speakerNotesDest"
fi
exit 0
