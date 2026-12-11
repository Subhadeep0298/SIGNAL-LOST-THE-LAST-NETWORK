extends SceneTree
func _init() -> void:
	await process_frame
	var ss = root.get_node("SignalSimulator")
	var nm = root.get_node("NetworkManager")
	var gs = root.get_node("GameState")
	var rm = root.get_node("ResourceManager")
	var data = root.get_node("Data")
	rm.weather = "clear"
	var harbor = data.location("harbor")
	var eas = data.location("eas")
	var w = nm.workshop_rx()
	var lb = ss.link_budget(nm.location_tx(harbor), w)
	print("workshop<-harbor snr %.1f pr %.1f obst %.1f %s" % [lb.snr, lb.pr_dbm, lb.obstacle_db, lb.blocked_by])
	lb = ss.link_budget(nm.location_tx(eas), w)
	print("workshop<-eas snr %.1f obst %.1f %s" % [lb.snr, lb.obstacle_db, lb.blocked_by])
	var tp = nm.tower_pos()
	var bearing = fposmod(rad_to_deg(atan2(harbor.map_pos.x - tp.x, -(harbor.map_pos.y - tp.y))), 360.0)
	print("bearing to harbor %.1f" % bearing)
	for ant in ["omni", "yagi"]:
		for h in [15.0, 20.0, 25.0]:
			for p in [2.0, 5.0, 10.0]:
				for b in [bearing, bearing + 40.0]:
					if ant == "omni" and b != bearing: continue
					var rxd = {"pos": tp, "height": h, "antenna": {"gain_dbi": nm.ANTENNAS[ant].gain_dbi, "beamwidth_deg": nm.ANTENNAS[ant].beamwidth_deg, "bearing_deg": b}, "bandwidth_hz": 25000.0, "noise_figure_db": 6.0}
					var down = ss.link_budget(nm.location_tx(harbor), rxd)
					var txd = {"pos": tp, "height": h, "power_w": p, "antenna": rxd.antenna, "freq_mhz": 98.6}
					var up = ss.link_budget(txd, nm.location_rx(harbor))
					print("%s h%d p%d b%d  down %.1f up %.1f obst %.1f %s" % [ant, h, p, b, down.snr, up.snr, down.obstacle_db, down.blocked_by])
	var t0 = Time.get_ticks_msec()
	var img = ss.coverage_image(nm.tower_tx(), 64)
	print("coverage ms ", Time.get_ticks_msec() - t0)
	quit()
