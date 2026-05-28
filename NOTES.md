Pre-Requisites:
* Getting-Started, step 2 uses wrong path for source file ('.env.example', NOT 'starter/.env.example')
* newgrp command not available on the ubuntu image, had to run: sudo apt install util-linux-extra
* python not installed, had to run: sudo apt install python3.14-venv
* encountered an issue with the snap install of awslocal, i had to remove aws-cli, download and extract awscli directly from amazonaws.com
* had to use cd /mnt/d/github... to get to my local (Windows) code repo to perform tflocal steps

Task 1 — Build a reusable VPC module:
* For aws_route_table I had to wrap the route in a dynamic block to implement the "when enabled" condition.

* Added aws_internet_gateway.main to the depends_on condition for the aws_nat_gateway as the subnet only has internet connectivity after the internet gateway is attached and the route table association is in place.