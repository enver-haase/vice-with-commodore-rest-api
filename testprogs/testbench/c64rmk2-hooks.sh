
C64RMK2PORT=ttyUSB0
#MK2CODENET=sudo `which mk2codenet`
MK2CODENET=mk2codenet

DUMMY=.dummyfile
RDUMMY=.dummyfile2
CDUMMY=.dummyfile3

# X and Y offsets for saved screenshots. when saving a screenshot in the
# computers reset/startup screen, the offset gives the top left pixel of the
# top left character on screen.
#C64RMK2SXO=53
#C64RMK2SYO=62

# $1 number of cycles (approx.) to wait
function c64rmk2_long_wait_cycles
{
#    echo -ne "<long_wait_cycles:"$1">"
    waittime2=`LANG="C" printf %.10f "$((1000000000 * $1 / 10000000))e-9"`
#    echo "waittime:["$waittime"]"
    echo -ne " ("
    read -s -t $waittime2
    echo -ne "w"
    read -s -t $waittime2
    echo -ne "a"
    read -s -t $waittime2
    echo -ne "i"
    read -s -t $waittime2
    echo -ne "t"
    read -s -t $waittime2
    echo -ne "i"
    read -s -t $waittime2
    echo -ne "n"
    read -s -t $waittime2
    echo -ne "g"
    read -s -t $waittime2
    echo -ne ")"
    read -s -t $waittime2
    echo -ne " "
    read -s -t $waittime2
}

function c64rmk2_check_environment
{
    if ! [ -x "$(command -v od)" ]; then
        echo 'Error: od is not installed.' >&2
        exit 1
    fi
    if [ $verbose == "1" ]; then
        echo "od found in: " `which od`
    fi
    if ! [ -x "$(command -v $MK2CODENET)" ]; then
        echo 'Error: '$MK2CODENET' is not installed.' >&2
        exit 1
    fi
    if [ $verbose == "1" ]; then
        echo $MK2CODENET" found in: " `which $MK2CODENET`
    fi
#    echo "c64rmk2_check_environment done"
}

function c64rmk2_reset
{
    $MK2CODENET -p $C64RMK2PORT --resetwait > /dev/null
#    echo "c64rmk2_reset done"
}

function c64rmk2_clear_returncode
{
    # clear the return code
    echo -ne "X" > $DUMMY
    $MK2CODENET -p $C64RMK2PORT -wb $DUMMY 0x187ff > /dev/null
    if [ "$?" != "0" ]; then exit -1; fi
#    echo "c64rmk2_clear_returncode done"
}

# $1: number in cycles to wait (caller adds 1 cycle for safety)
function c64rmk2_poll_returncode
{
    # poll return code
    echo -ne "X" > $DUMMY
    RET="58"
#    RET="58"
#    echo "poll1:" "$RET"
    waittime=$1
#    echo "<waittime:["$waittime"]>"
    SECONDSSTART=$SECONDS
    SECONDSEND=$(($SECONDSSTART + 1 + ($waittime / 1000000)))
#    echo "SECONDSSTART:"$SECONDSSTART
#    echo "SECONDSEND:"$SECONDSEND
# a alot of timing dependend tests will fail when we poll the result before the
# test was finished - so we must sleep until the timeout and THEN check
    c64rmk2_long_wait_cycles $waittime

    while [ "$RET" = "58" ]
    do
#        echo 1:$SECONDS $SECONDSEND
#        echo cmd: $MK2CODENET -p $C64RMK2PORT -rb $DUMMY 0x187ff 1
        $MK2CODENET -p $C64RMK2PORT -rb $DUMMY 0x187ff 1 > /dev/null
        r=$?
#        echo 2:$SECONDS $SECONDSEND
#        SECONDSEND=$((SECONDSEND + 1))
        if [ "$r" != "0" ]; then
            echo "error: "$MK2CODENET" returned "$r
            exit -1;
        fi
# use od to convert to hex, and remove the file offset
        e=`od -t x1 -N1 $DUMMY | sed "s/[0-9]* //g"`
#        echo "e:"$e
# only use the first two characters
        RET=${e:0:2}
#        echo "poll:" "$RET" "secs:" "$SECONDS" "secsend:" "$SECONDSEND"
        if [ "$RET" = "58" ]; then
            if [ $SECONDS -gt $SECONDSEND ]
            then
                echo -ne "[timeout after "$(($SECONDSEND - $SECONDSSTART))"secs when waiting for return code] "
                RET=1
                return $RET
            fi
        fi
#        sleep 1
    done;

    if [ "$RET" = "ff" ]; then
        RET=255
    fi

#    echo "c64rmk2_poll_returncode done"
#    echo "poll:" "$RET"
    return $RET
}

################################################################################

# called once before any tests run
function c64rmk2_prepare
{
    true
}

# $1  option
# $2  test path
function c64rmk2_get_options
{
#    echo c64rmk2_get_options "$1"
    exitoptions=""
    case "$1" in
        "default")
                exitoptions=""
            ;;
        # FIXME: the returned options must be the same as for VICE to make the
        #        selective test-runs work
        "vicii-pal")
                exitoptions="-pal"
            ;;
        "vicii-ntsc")
                exitoptions="-ntsc"
            ;;
        "vicii-ntscold")
                exitoptions="-ntscold"
            ;;
        "cia-old")
                exitoptions="-ciamodel 0"
                new_cia_enabled=0
            ;;
        "cia-new")
                exitoptions="-ciamodel 1"
                new_cia_enabled=1
            ;;
        "sid-old")
                exitoptions="-sidenginemodel 256"
                new_sid_enabled=0
            ;;
        "sid-new")
                exitoptions="-sidenginemodel 257"
                new_sid_enabled=1
            ;;
        "reu512k")
                reu_enabled=1
            ;;
        "geo512k")
                georam_enabled=1
            ;;
        *)
                exitoptions=""
#                if [ "${1:0:9}" == "mountd64:" ]; then
#                    echo -ne "(disk:${1:9}) "
#                    chmount -d64 "$2/${1:9}" > /dev/null
#                    if [ "$?" != "0" ]; then exit -1; fi
#                fi
#                if [ "${1:0:9}" == "mountg64:" ]; then
#                    echo -ne "(disk:${1:9}) "
#                    chmount -g64 "$2/${1:9}" > /dev/null
#                    if [ "$?" != "0" ]; then exit -1; fi
#                fi
#                if [ "${1:0:9}" == "mountcrt:" ]; then
#                    echo -ne "(cartridge:${1:9}) "
#                    chmount -crt "$2/${1:9}" > /dev/null
#                    if [ "$?" != "0" ]; then exit -1; fi
#                    dd if="$2/${1:9}" bs=1 skip=23 count=1 of=$CDUMMY 2> /dev/null > /dev/null
#                fi
            ;;
    esac
}


# $1  option
# $2  test path
function c64rmk2_get_cmdline_options
{
#    echo c64rmk2_get_cmdline_options "$1"
    exitoptions=""
    case "$1" in
        # FIXME: the returned options must be the same as for VICE to make the
        #        selective test-runs work
        "PAL")
                exitoptions="-pal"
            ;;
        "NTSC")
                exitoptions="-ntsc"
            ;;
        "NTSCOLD")
                exitoptions="-ntscold"
            ;;
        "8565") # "new" PAL
                exitoptions=""
            ;;
        "8562") # "new" NTSC
                exitoptions=""
            ;;
        "6526") # "old" CIA
                exitoptions="-ciamodel 0"
                new_cia_enabled=0
            ;;
        "6526A") # "new" CIA
                exitoptions="-ciamodel 1"
                new_cia_enabled=1
            ;;
    esac
}

################################################################################
# reset
# run test program
# exit when write to d7ff occurs (any value)
# exit after $timeout cycles
# save a screenshot at exit - success or failure is determined by comparing screenshots

# $1  test path
# $2  test program name
# $3  timeout cycles
##function c64rmk2_run_screenshot
##{
##}

################################################################################
# reset
# run test program
# exit when write to d7ff occurs - the value written determines success (=1) or fail (other > 1)
# exit after $timeout cycles
# save a screenshot at exit (?)

# $1  test path
# $2  test program name
# $3  timeout cycles
function c64rmk2_run_exitcode
{
        # reset
        c64rmk2_reset
        # run program
        c64rmk2_clear_returncode
        $MK2CODENET --progress -p $C64RMK2PORT -x "$1"/"$2"
        if [ "$?" != "0" ]; then exit -1; fi
        filelength=`wc -c < "$1"/"$2"`
        waittime=$(($3 + 1))
#        echo "filelength":$filelength
#        echo "waittime":$waittime
# loading one byte takes ~1800...2000 cycles in the kernal
        filelength=$(($filelength * 1500))
#        echo "filelength":$filelength
        waittime=$(($waittime - $filelength))
#        echo "waittime":$waittime
        c64rmk2_poll_returncode $waittime
        exitcode=$?
#    echo "exited with: " $exitcode
}

