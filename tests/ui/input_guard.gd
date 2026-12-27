extends RefCounted

# Klatki testu trwają dłużej na obciążonym komputerze, więc drugie kliknięcie nie może ścigać się z zegarem.
# Zatrzymanie trzeba wywołać przed pierwszym await po akcji, która włączyła blokadę.

# Blokada całego ekranu po turze, decyzji albo reakcji (MainShell).
static func hold(shell: MainShell) -> void:
	_timer(shell).paused = true

# Czeka na samo zdjęcie blokady, a nie przez stały czas; jeszcze jedna klatka usuwa ją z drzewa.
static func wait_out(shell: MainShell) -> void:
	if shell._click_blocker != null:	# przy niskim FPS mogła już minąć
		_timer(shell).paused = false
	for i in 10000:
		if shell._click_blocker == null:
			break
		await shell.get_tree().process_frame
	if shell._click_blocker != null:
		push_error("Blokada klikania nie zniknęła mimo czekania przez 10000 klatek")
	await shell.get_tree().process_frame

static func _timer(shell: MainShell) -> Timer:
	return shell._click_blocker.get_child(0)

# Blokada panelu (ProvinceActions, DefenseActions, ConflictSection, ActionPanel). Musi już działać.
static func prolong(panel: Control) -> void:
	assert(panel._guard_until_msec > 0, "akcja nie włączyła blokady")
	panel._guard_until_msec = Time.get_ticks_msec() + 600000

static func expire(panel: Control) -> void:
	panel._guard_until_msec = 0
