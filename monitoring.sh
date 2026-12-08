#!/bin/bash

architecture=$(uname -a)
physical_cpu=$(grep "physical id" /proc/cpuinfo | sort -u | wc -l)
virtual_cpu=$(grep "processor" /proc/cpuinfo | wc -l)

total_mem=$(free -m | awk '/^Mem:/ {print $2}')
used_mem=$(free -m | awk '/^Mem:/ {print $3}')
mem_usage_rate=$(free -m | awk '/^Mem:/ {printf "%.2f%%\n", $3/$2 * 100}')

total_disk=$(df -m | awk '/^\/dev/ {total_sum += $2} END {printf "%.0f\n", total_sum / 1024}')
used_disk=$(df -m | awk '/^\/dev/ {used_sum += $3} END {print used_sum}')
disk_usage_rate=$(df -m | awk '/^\/dev/ {total_sum += $2; used_sum += $3} END {printf  "%.2f%%\n", used_sum/total_sum * 100}')

cpu_lord=$(top -bn1 | awk '/^%Cpu/ {print 100-$8}')

last_boot=$(uptime -s | cut -d: -f1,2)

if lsblk -o TYPE | grep -q "lvm"; then
    lvm_use="yes"
else
    lvm_use="no"
fi

tcp_conn=$(ss -ta | grep -c "ESTAB")

user_log=$(who | wc -l)

ip_addr=$(hostname -I | awk '{print $1}')
mac_addr=$(ip link | awk '/link\/ether/ {print $2; exit}')

sudo_cmd=$(journalctl _COMM=sudo 2>/dev/null | grep -c "COMMAND")

message="#Architecture: $architecture
#Physical CPU: $physical_cpu
#vCPU: $virtual_cpu
#Memory Usage: ${used_mem}/${total_mem}MB ($mem_usage_rate)
#Disk Usage: ${used_disk}/${total_disk}Gb ($disk_usage_rate)
#CPU load: ${cpu_lord}%
#Last boot: ${last_boot}
#LVM use: ${lvm_use}
#TCP Connections: ${tcp_conn} ESTABLISHED
#User log: ${user_log}
#Network: IP ${ip_addr} (${mac_addr})
#Sudo: ${sudo_cmd} cmd"

echo "$message"
wall "$message"
