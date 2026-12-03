; Generation 1.5 custom held items that need more room than the
; Effect Commands and Battle Core banks have left.
; Everything here is reached with farcall/callfar.

CheckNullField:
; Null Field: while a Pokemon holding it is active and hasn't fainted, the
; other side's held item does nothing. Called by GetActiveMonItem.
; Input: b = held item id, c = LOW(wBattleMonItem or wEnemyMonItem).
; Output: c = 1 and b = NO_ITEM if suppressed, else c = 0 and b unchanged.
	assert LOW(wBattleMonItem) != LOW(wEnemyMonItem)
	ld hl, wEnemyMonItem
	ld a, c
	ld c, 0
	cp LOW(wBattleMonItem)
	jr z, .got_other_side
	ld hl, wBattleMonItem
.got_other_side
	ld a, [hl]
	cp NULL_FIELD
	ret nz

; the Null Field holder must still be standing
	ld a, l
	ld hl, wBattleMonHP
	cp LOW(wBattleMonItem)
	jr z, .got_hp
	ld hl, wEnemyMonHP
.got_hp
	ld a, [hli]
	or [hl]
	ret z

	lb bc, NO_ITEM, 1
	ret

_DamageStatItemBoosts:
; Called from DamageStatItemBoosts (Effect Commands) before the stats are
; truncated: de = attacking stat, bc = defending stat. Returns both modified.
	call GutsTokenBoost
	; fallthrough

EvioliteBoost:
; Eviolite: bc = the target's Defense or Special Defense for this hit.
; Multiply it by 1.5 if the target holds Eviolite and can still evolve.
	push bc
	callfar GetOpponentItem
	ld a, b
	pop bc
	cp HELD_EVIOLITE
	ret nz

; the target's real species (ignores Transform)
	ldh a, [hBattleTurn]
	and a
	ld a, [wTempEnemyMonSpecies]
	jr z, .got_species
	push bc
	ld a, MON_SPECIES
	call BattlePartyAttr
	pop bc
	ld a, [hl]
.got_species

; can evolve if its evolution list isn't empty
	push bc
	dec a
	ld c, a
	ld b, 0
	ld hl, EvosAttacksPointers
	add hl, bc
	add hl, bc
	ld a, BANK(EvosAttacksPointers)
	call GetFarWord
	ld a, BANK("Evolutions and Attacks")
	call GetFarByte
	pop bc
	and a
	ret z

; bc += bc / 2
	ld h, b
	ld l, c
	srl h
	rr l
	add hl, bc
	ld b, h
	ld c, l
	ret

GutsTokenBoost:
; Guts Token: while the user has a status condition, its Attack and Special
; Attack count as one stage higher (1.5x) for damage. de = attacking stat.
	push bc
	callfar GetUserItem
	ld a, b
	pop bc
	cp HELD_GUTS_TOKEN
	ret nz
	ld a, BATTLE_VARS_STATUS
	call GetBattleVar
	and a
	ret z
	ld h, d
	ld l, e
	srl h
	rr l
	add hl, de
	ld d, h
	ld e, l
	ret

CursedStoneCheck:
; Cursed Stone: if the target holds it and the user's physical move damaged it
; this turn (not a Substitute), 30% chance to Disable that move for 1-7 turns,
; the same way the Disable move does. Works even if the holder fainted.
	ld a, [wCursedStoneHit]
	and a
	ret z
	xor a
	ld [wCursedStoneHit], a

	ld a, [wAttackMissed]
	and a
	ret nz
	ld hl, wCurDamage
	ld a, [hli]
	or [hl]
	ret z

	ld a, [wPlayerMoveStructCategory]
	ld b, a
	ldh a, [hBattleTurn]
	and a
	jr z, .got_category
	ld a, [wEnemyMoveStructCategory]
	ld b, a
.got_category
	ld a, b
	cp MOVE_CATEGORY_PHYS
	ret nz

	callfar GetOpponentItem
	ld a, b
	cp HELD_CURSED_STONE
	ret nz

; the user must still be standing
	ld hl, wBattleMonHP
	ldh a, [hBattleTurn]
	and a
	jr z, .got_hp
	ld hl, wEnemyMonHP
.got_hp
	ld a, [hli]
	or [hl]
	ret z

; can't stack with an existing Disable
	ld de, wPlayerDisableCount
	ld hl, wBattleMonMoves
	ldh a, [hBattleTurn]
	and a
	jr z, .got_moves
	ld de, wEnemyDisableCount
	ld hl, wEnemyMonMoves
.got_moves
	ld a, [de]
	and a
	ret nz

	call BattleRandom
	cp 30 percent
	ret nc

	ld a, BATTLE_VARS_MOVE
	call GetBattleVar
	cp STRUGGLE
	ret z

; find the move's slot (moves called by Metronome etc. aren't in the moveset)
	ld b, a
	ld c, -1
.find_slot
	inc c
	ld a, c
	cp NUM_MOVES
	ret z
	ld a, [hli]
	cp b
	jr nz, .find_slot

; disable count: high nybble = slot + 1, low nybble = turns (2-8, ticks before use)
	push bc
.random_turns
	call BattleRandom
	and 7
	jr z, .random_turns
	inc a
	pop bc
	inc c
	swap c
	add c
	ld [de], a

	ld hl, wDisabledMove
	ldh a, [hBattleTurn]
	and a
	jr z, .got_disabled_move_pointer
	inc hl
.got_disabled_move_pointer
	ld a, b
	ld [hl], a
	ld [wNamedObjectIndex], a
	call GetMoveName
	ld hl, CursedStoneDisabledText
	jp StdBattleTextbox
