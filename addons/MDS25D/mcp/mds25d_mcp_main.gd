@tool
extends "res://addons/MetroidvaniaDeveloperSystem/mcp/mds_mcp_main.gd"
## MDS's MCP server with MDS 2.5D's tools, for use without the editor window (with an editor open the
## add-on adds them itself). Give a client this script in place of MDS's own:
##   godot --headless --no-header --path <project> --script res://addons/MDS25D/mcp/mds25d_mcp_main.gd [-- --tier=read|author|full]

static func _static_init() -> void:
	var protocol := load("res://addons/MetroidvaniaDeveloperSystem/mcp/mds_mcp_protocol.gd") as Script
	if protocol and protocol.can_instantiate():
		protocol.call(&"register_group", load("res://addons/MDS25D/mcp/mds25d_mcp_tools.gd"))
