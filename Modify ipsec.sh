#!/bin/bash

echo > /etc/ipsec.conf
cat >> /etc/ipsec.conf<<EOF


conn strongswan-fgthk1
      left=%defaultroute
      leftsubnet=0.0.0.0/0
#     leftid=@strongswan

      right=%any
      rightsubnet=0.0.0.0/0
      rightid=@fgthk1

      keyexchange=ikev2
      ike=aes256-sha256-modp2048
      ikelifetime=86400s
      esp=aes256-sha256-modp2048
      lifetime=43200s
      forceencaps=yes
      authby=secret
      auto=add



conn strongswan-fgthk2
      left=%defaultroute
      leftsubnet=0.0.0.0/0
#     leftid=@strongswan

      right=%any
      rightsubnet=0.0.0.0/0
      rightid=@fgthk2

      keyexchange=ikev2
      ike=aes256-sha256-modp2048
      ikelifetime=86400s
      esp=aes256-sha256-modp2048
      lifetime=43200s
      forceencaps=yes
      authby=secret
      auto=add



conn strongswan-fgthk3
      left=%defaultroute
      leftsubnet=0.0.0.0/0
#     leftid=@strongswan

      right=%any
      rightsubnet=0.0.0.0/0
      rightid=@fgthk3

      keyexchange=ikev2
      ike=aes256-sha256-modp2048
      ikelifetime=86400s
      esp=aes256-sha256-modp2048
      lifetime=43200s
      forceencaps=yes
      authby=secret
      auto=add




conn strongswan-fgthk4
      left=%defaultroute
      leftsubnet=0.0.0.0/0
#     leftid=@strongswan

      right=%any
      rightsubnet=0.0.0.0/0
      rightid=@fgthk4

      keyexchange=ikev2
      ike=aes256-sha256-modp2048
      ikelifetime=86400s
      esp=aes256-sha256-modp2048
      lifetime=43200s
      forceencaps=yes
      authby=secret
      auto=add




conn strongswan-fgt1
      left=%defaultroute
      leftsubnet=0.0.0.0/0
#     leftid=@strongswan

      right=%any
      rightsubnet=0.0.0.0/0
      rightid=@fgt1

      keyexchange=ikev2
      ike=aes256-sha256-modp2048
      ikelifetime=86400s
      esp=aes256-sha256-modp2048
      lifetime=43200s
      forceencaps=yes
      authby=secret
      auto=add




conn strongswan-fgt2
      left=%defaultroute
      leftsubnet=0.0.0.0/0
#     leftid=@strongswan

      right=%any
      rightsubnet=0.0.0.0/0
      rightid=@fgt2

      keyexchange=ikev2
      ike=aes256-sha256-modp2048
      ikelifetime=86400s
      esp=aes256-sha256-modp2048
      lifetime=43200s
      forceencaps=yes
      authby=secret
      auto=add




conn strongswan-fgt3
      left=%defaultroute
      leftsubnet=0.0.0.0/0
#     leftid=@strongswan

      right=%any
      rightsubnet=0.0.0.0/0
      rightid=@fgt3

      keyexchange=ikev2
      ike=aes256-sha256-modp2048
      ikelifetime=86400s
      esp=aes256-sha256-modp2048
      lifetime=43200s
      forceencaps=yes
      authby=secret
      auto=add




conn strongswan-fgt4
      left=%defaultroute
      leftsubnet=0.0.0.0/0
#     leftid=@strongswan

      right=%any
      rightsubnet=0.0.0.0/0
      rightid=@fgt4

      keyexchange=ikev2
      ike=aes256-sha256-modp2048
      ikelifetime=86400s
      esp=aes256-sha256-modp2048
      lifetime=43200s
      forceencaps=yes
      authby=secret
      auto=add



conn strongswan-fgt5
      left=%defaultroute
      leftsubnet=0.0.0.0/0
#     leftid=@strongswan

      right=%any
      rightsubnet=0.0.0.0/0
      rightid=@fgt5

      keyexchange=ikev2
      ike=aes256-sha256-modp2048
      ikelifetime=86400s
      esp=aes256-sha256-modp2048
      lifetime=43200s
      forceencaps=yes
      authby=secret
      auto=add

EOF

ipsec restart
