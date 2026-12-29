.386
.model flat, stdcall

include common.inc
include d3d.inc

.code

InitWndControl proc
	; Overwrite available window sizes with config values (10 combinations)
	mov edi, nepbase
	add edi, 6F04C8h
	xor ecx, ecx
	
wnd_size_loop:
	inc ecx
	mov eax, wndw
	mov [edi], eax
	mov eax, wndh
	mov [edi+4], eax
	add edi, 8
	cmp ecx, 10
	jl wnd_size_loop
	ret
	
InitWndControl endp

; --- KeepAlive (port of MegaresolutionNeptunia's KeepAlive) -------------------
; Keeps the engine believing the window is focused and unpaused even when the
; window loses focus, so the game keeps rendering/audio alive (companion to the
; occluded-present skip). The engine writes its focus and paused flags only from
; the WndProc focus handlers, which we swallow, so once forced they stay forced.
; Engine offsets are preferred-base (0x400000) relative; nepbase is the ACTUAL
; load base found via the PEB, so these add directly to nepbase:
;   MAIN_WNDPROC       = nepbase + 398C50h  (entry bytes: 55 8B EC 56 57)
;   WINDOW_FOCUS_FLAG  = nepbase + 47C95C4h (DWORD, 1 = focused)
;   GLOBAL_PAUSED_FLAG = nepbase + 7B61F4h  (BYTE, 0 = running)

ka_orig_bytes	db 5 dup(?)

; Force the focus/unpaused state. eax = focus value (1 = focused, 0 = unfocused).
KaForceFocused proc
	; eax = focus value: 1 = focused (input works), 0 = unfocused (engine ignores input)
	mov ecx, nepbase
	add ecx, 47C95C4h
	mov dword ptr [ecx], eax
	mov ecx, nepbase
	add ecx, 7B61F4h
	mov byte ptr [ecx], 0
	ret
KaForceFocused endp

; Install the E9 hook at the WndProc entry. Clobbers eax, ecx.
KaInstallHook proc
	mov eax, nepbase
	add eax, 398C50h
	mov byte ptr [eax], 0E9h
	mov ecx, offset KaWndProcDetour
	sub ecx, eax
	sub ecx, 5
	mov [eax+1], ecx
	ret
KaInstallHook endp

; Restore the saved original 5 bytes at the WndProc entry. Clobbers eax, ecx, esi, edi.
KaRestoreOrig proc
	mov esi, nepbase
	add esi, 398C50h
	mov edi, offset ka_orig_bytes
	mov ecx, 5
ka_restore_loop:
	mov al, [edi]
	mov [esi], al
	inc edi
	inc esi
	dec ecx
	jnz ka_restore_loop
	ret
KaRestoreOrig endp

; KaSetAudio: drive the engine's own audio mute/unmute path. eax = 1 to mute,
; 0 to unmute. Gated on mute_unfocused. Calls the engine's 00865890 (audio flag)
; and 008658B0 (master volume) - the same cdecl pair, one caller-cleaned stack
; arg each, that the engine's WndProc uses on focus/unfocus. Clobbers eax, ecx,
; edx.
KaSetAudio proc
	cmp byte ptr [mute_unfocused], 0
	je ksa_ret
	push ebx
	push esi
	push edi
	push ebp
	push eax			; save the requested state
	mov ecx, nepbase
	add ecx, 465890h
	push eax			; 1 = mute, 0 = unmute
	call ecx
	add esp, 4			; caller cleans the cdecl arg
	pop eax			; reload; the engine call may clobber eax
	mov ecx, nepbase
	add ecx, 4658B0h
	push eax
	call ecx
	add esp, 4
	pop ebp
	pop edi
	pop esi
	pop ebx
ksa_ret:
	ret
KaSetAudio endp

; stdcall LRESULT WndProc(HWND, UINT, WPARAM, LPARAM):
; [esp+4]=hWnd [esp+8]=msg [esp+0Ch]=wParam [esp+10h]=lParam
KaWndProcDetour proc
	cmp dword ptr [esp+8], 6		; WM_ACTIVATE
	je ka_detour_activate
	cmp dword ptr [esp+8], 8		; WM_KILLFOCUS
	je ka_detour_unfocus
	; Forward to the original WndProc: save regs, restore its first 5 bytes so the
	; real code runs, push the 4 args, call it, then re-install the hook.
	push ebx
	push esi
	push edi
	push eax
	push ecx
	push edx
	call KaRestoreOrig
	pop edx
	pop ecx
	pop eax
	pop edi
	pop esi
	pop ebx
	push dword ptr [esp+10h]		; lParam
	push dword ptr [esp+10h]		; wParam
	push dword ptr [esp+10h]		; msg
	push dword ptr [esp+10h]		; hWnd
	mov eax, nepbase
	add eax, 398C50h
	call eax				; original WndProc, result in eax
	push eax				; keep result across the re-install
	push edi
	push ebx
	call KaInstallHook
	pop ebx
	pop edi
	pop eax
	ret 16				; clean HWND/UINT/WPARAM/LPARAM

; Real unfocus (WM_KILLFOCUS, or WM_ACTIVATE reporting the window inactive).
; KeepAlive still swallows the message below; we drive the engine's audio and focus flag.
ka_detour_unfocus:
	mov eax, 1
	call KaSetAudio
	cmp dword ptr [block_input], 0
	je kdu_keep_focus
	xor eax, eax			; BlockInputUnfocused on -> focus=0, engine ignores input
	jmp ka_detour_force
kdu_keep_focus:
	mov eax, 1		; BlockInputUnfocused off -> keep focused
	jmp ka_detour_force

; WM_ACTIVATE: the low word of wParam is the activation state (0 = inactive).
ka_detour_activate:
	mov eax, dword ptr [esp+0Ch]	; wParam
	and eax, 0FFFFh
	test eax, eax
	jz ka_detour_unfocus		; inactive -> treat as unfocus
	xor eax, eax			; activated -> unmute
	call KaSetAudio
	mov eax, 1		; focused -> focus=1
	jmp ka_detour_force

ka_detour_force:
	call KaForceFocused
	xor eax, eax			; swallow the focus message
	ret 16
KaWndProcDetour endp

; Save the original WndProc entry bytes, force the focused/unpaused state, and
; install the hook. The exe is already RWX (MakeModuleWritable ran earlier).
; Skipped entirely when KeepAliveUnfocused is off, so the engine keeps its native
; focus/pause behavior.
InitKeepAlive proc
	cmp dword ptr [ka_unfocused], 0
	je ka_keepalive_off
	mov esi, nepbase
	add esi, 398C50h
	mov edi, offset ka_orig_bytes
	mov ecx, 5
ka_save_loop:
	mov al, [esi]
	mov [edi], al
	inc esi
	inc edi
	dec ecx
	jnz ka_save_loop
	mov eax, 1		; start focused
	call KaForceFocused
	call KaInstallHook
	ret
ka_keepalive_off:
	ret
InitKeepAlive endp

end