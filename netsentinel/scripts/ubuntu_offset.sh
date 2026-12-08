#!/bin/bash
for i in $(seq 1 9); do
  t1=$(date +%s.%N)
  r=$(ssh -o ControlMaster=auto -o ControlPersist=120 -o "ControlPath=/tmp/ns-ssh-%r@%h" anonymous@10.10.3.10 'date +%s.%N')
  t2=$(date +%s.%N)
  echo "$t1 $r $t2"
done | awk '{m=($1+$3)/2; print m-$2}' | sort -g | sed -n 5p
