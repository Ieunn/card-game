extends "res://test/input.gd"

# Render timing is opt-in. A zero driver counter means this backend did not report it.
var viewport: RID
var redraws := 0
var pile_draws := 0


func run() -> void:
	viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await measure("home")
	app.action("collection")
	app.screen.command("edit", "")
	var card: String = app.screen.draft.cards.front()
	await measure("album", func(i): app.screen.command("remove" if i % 2 == 0 else "add", card))
	app.home()
	var hand := ["star", "cherry", "frog", "bird", "bandit", "dots", "koi", "fawn"]
	var row := ["duck", "gecko", "peach", "fox"]
	app._stage(Fixtures.WithHand(hand, row))
	app.screen.stand.draw.connect(func(): redraws += 1)
	app.screen.piles.draw.connect(func(): pile_draws += 1)
	await measure("stage")
	await move_to(app.screen.cards.hand[0].center())
	press(true)
	await move_to(Vector2(800, 360))
	if not app.screen.pointer.dragging:
		printerr("Expected a drag on a full stage")
		app.request_exit(1)
		return
	await measure("drag", func(i): position_mouse(Vector2(800 + 440 * sin(i * 0.08), 360)))
	if redraws > 300 or pile_draws > 0:
		printerr("Unexpected redraws while dragging ", redraws, " / ", pile_draws)
		app.request_exit(1)
		return
	await move_to(Vector2(50, 800))
	press(false)
	app._setting("motion")
	await measure("reduced")
	print("PASS render")
	app.request_exit()


func measure(label: String, input := Callable()) -> void:
	await frames(40)
	redraws = 0
	pile_draws = 0
	var cpu := []
	var gpu := []
	var wall := []
	var calls := []
	for i in 300:
		var start := Time.get_ticks_usec()
		if input.is_valid():
			input.call(i)
		await process_frame
		wall.append((Time.get_ticks_usec() - start) / 1000.0)
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("BENCH ", label, " (median/p95 ms) cpu=", percentiles(cpu), " gpu=", percentiles(gpu),
		" interval=", percentiles(wall), " calls=", percentiles(calls), " stand/piles=", redraws, "/", pile_draws)


func percentiles(values: Array) -> String:
	values.sort()
	return "%.3f/%.3f" % [values[149], values[284]]
