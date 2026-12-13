#!/usr/bin/bash

amixer sset 'Master' 40% &
brightnessctl set 25% &
wait

notify-send -t 3000 "Volume : 40
Screen : 25"
