package auction.policies

# Ensure that every VPC has at least one subnet.
deny[msg] {
    vpc := data.models.vpcs[_]
    count_subnets(vpc) == 0
    msg = sprintf("VPC %s must have at least one subnet.", [vpc.id])
}

count_subnets(vpc) {
    vpc.subnets[_; _]
}
