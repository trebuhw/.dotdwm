#!/usr/bin/bash

amixer sset 'Master' 50% &
brightnessctl set 25% &
wait

notify-send -t 3000 "Volume : 50
Screen : 25"
