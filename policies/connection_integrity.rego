package auction.policies

# Ensure that every flow has both a source and a target node.
deny[msg] {
    flow := data.models.flows[_]
    flow.source_node_id == ""
    msg = sprintf("Flow %s is missing a source node.", [flow.id])
}

deny[msg] {
    flow := data.models.flows[_]
    flow.target_node_id == ""
    msg = sprintf("Flow %s is missing a target node.", [flow.id])
}

# Example: Prevent data flows from crossing boundaries unless they are explicitly marked as cross-boundary.
# Note: This requires mapping nodes to boundaries, which is not yet fully implemented in the data model.
# For now, we just ensure that flows have a valid type.
deny[msg] {
    flow := data.models.flows[_]
    flow.type == ""
    msg = sprintf("Flow %s is missing a flow type.", [flow.id])
}
