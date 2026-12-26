extends RefCounted
## The scripted run to night 3 with hunger, thirst, cold and the weather on
## (chosen by Block on a card, 2026-12-26, question 88001): the same road as
## tests/smoke_night3_run.gd, played by a player who also has to stay alive.
## It drinks at the nearest stream when thirsty, eats raw eggs from nests when
## hungry, warms up by its fire when cold, cuts more wood, sleeps in the hut
## it built, and must be alive and well when the third night falls. A merge
## that makes the opening unsurvivable fails this step.
##
## The weather is the test world's own for its first three days (a fixed
## seed, so every run sees the same sky).
## Found by tests/step_finder.gd; it finds its own site, away from the other run's.

const Road := preload("res://tests/smoke_night3_run.gd")


static func run(t) -> void:
	print("-- the run to night 3 with hunger, thirst, cold and the weather on")
	Road.play(t, true)
