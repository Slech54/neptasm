.686
.xmm
.model flat, stdcall

include common.inc

.code

renderwi		dd ?
renderhi		dd ?
defwi			dd 1920
defhi			dd 1080
defwf			dd 1920.0
defhf			dd 1080.0
renderwf		dd ?
renderhf		dd ?

cfg_res_scale	db "Resolution scaling: %f",0
cfg_res_width	db "Window width: %d",0
cfg_res_height	db "Window height: %d",0
cfg_fps_unlock	db "FPS Unlock: %d",0
cfg_cam_unlock	db "Camera unlock: %d",0

aspect_ratio	dd 1.77778
uiscalew		dd ?
uiscaleh		dd ?
;				Value		sscanf format			callback if value > 0
renderres		dd 1.0,		offset cfg_res_scale,	0
wndw			dd 1920,	offset cfg_res_width,	0
wndh			dd 1080,	offset cfg_res_height,	0
fps_unlock		dd 1,		offset cfg_fps_unlock,	UnlockFPS
cam_unlock		dd 1,		offset cfg_cam_unlock,	UnlockCamera

; --- Boolean toggles. These are NOT in the sscanf table above because that table
; --- only parses integers ("%d"/"%f"). The toggles accept true/false (Megaresolution
; --- style) as well as 1/0, so they are parsed by ParseBoolToggles below. Defaults
; --- preserve the current behavior.
ka_unfocused		dd 1		; KeepAliveUnfocused
occ_skip			dd 1		; OcclusionSkip
occ_report			dd 0		; OcclusionSkipReportOccluded
mute_unfocused		dd 0		; MuteOnUnfocused
block_input		dd 0		; BlockInputUnfocused

bool_str	db 64 dup(0)

cfg_bka	db "KeepAliveUnfocused: %63s",0
cfg_bos	db "OcclusionSkip: %63s",0
cfg_bor	db "OcclusionSkipReportOccluded: %63s",0
cfg_bmu	db "MuteOnUnfocused: %63s",0
cfg_bbi	db "BlockInputUnfocused: %63s",0

; Boolean table: [format offset][storage offset]
bool_tab:
	dd offset cfg_bka, offset ka_unfocused
	dd offset cfg_bos, offset occ_skip
	dd offset cfg_bor, offset occ_report
	dd offset cfg_bmu, offset mute_unfocused
	dd offset cfg_bbi, offset block_input

uiw				dd ?
uih				dd ?
uw_ui_margin	dd ?

cfg				dd ?
buf				dd ?

open_fail		db "Couldn't read "
cfgname			db "nep.ini",0
filemode		db "rb",0

; ParseBoolToggles: test the current config line (buf) against the five boolean
; toggles in bool_tab. Accepts true/false (Megaresolution style) and 1/0; anything
; else is treated as false. Returns eax=1 if a toggle matched and its value was
; stored, eax=0 if the line is not a boolean toggle. Preserves esi/edi/ebx.
; Uses the CRT sscanf, same as the integer config table above.
ParseBoolToggles proc
	push esi
	push edi
	push ebx
	mov esi, offset bool_tab
	mov ebx, 5
pbt_loop:
	push offset bool_str	; 3rd arg: value string buffer
	push dword ptr [esi]	; 2nd arg: "Name: %63s" format
	push buf			; 1st arg: the config line
	call sscanf
	add esp, 12
	test eax, eax
	jnz pbt_matched
	add esi, 8
	dec ebx
	jnz pbt_loop
	xor eax, eax			; not a boolean toggle
	jmp pbt_done
pbt_matched:
	movzx eax, byte ptr [bool_str]
	cmp al, 74h			; 't'
	je pbt_set_true
	cmp al, 54h			; 'T'
	je pbt_set_true
	cmp al, 31h			; '1'
	je pbt_set_true
pbt_set_false:
	mov edi, dword ptr [esi+4]	; storage address
	mov dword ptr [edi], 0
	mov eax, 1
	jmp pbt_done
pbt_set_true:
	mov edi, dword ptr [esi+4]
	mov dword ptr [edi], 1
	mov eax, 1
pbt_done:
	pop ebx
	pop edi
	pop esi
	ret
ParseBoolToggles endp

LoadConfig proc
	push eax
	push ebx
	push edi
	
	push offset filemode
	push offset cfgname
	call fopen
	add esp, 8		; cdecl be like
	test eax, eax
	jz load_config_fail
	mov cfg, eax
	
	push 1024
	call malloc
	add esp, 4
	test eax, eax
	jz load_config_fail
	mov buf, eax
	
config_line_read_loop:
	push cfg
	push 1024
	push buf
	call fgets
	add esp, 12
	test eax, eax
	jz config_read_done
	call ParseBoolToggles
	test eax, eax
	jnz config_line_read_loop
	mov edi, offset renderres
	
config_check_setting_loop:
	push edi
	push [edi+4]
	push buf
	call sscanf
	add esp, 12
	test eax, eax
	jnz config_check_callback
	cmp edi, offset cam_unlock
	je config_line_read_loop
	add edi, 12
	jmp config_check_setting_loop
	
config_check_callback:
	mov eax, [edi]
	test eax, eax
	jz config_line_read_loop
	mov eax, [edi+8]
	test eax, eax
	jz config_line_read_loop
	call eax
	jmp config_line_read_loop
	
config_read_done:
	push cfg
	call fclose
	add esp, 4
	
	; uiscalew & uiscaleh are used by UI scaling code in d3dctx.asm
	cvtsi2ss xmm7, wndw
	mulss xmm7, renderres
	movss renderwf, xmm7
	cvtss2si eax, xmm7
	mov renderwi, eax
	
	movss xmm6, defwf
	divss xmm7, xmm6
	movss uiscalew, xmm7
	
	cvtsi2ss xmm7, wndh
	mulss xmm7, renderres
	movss renderhf, xmm7
	cvtss2si eax, xmm7
	mov renderhi, eax
	
	movss xmm6, defhf
	divss xmm7, xmm6
	movss uiscaleh, xmm7
	
	; Calculate aspect ratio from user-supplied width & height
	movss xmm6, renderhf
	movss xmm7, renderwf
	divss xmm7, xmm6
	movss aspect_ratio, xmm7
	
	; UI scaling for ultrawide to show up at 16:9 ratio
	movss uih, xmm6
	mov eax, 1.77778
	movd xmm7, eax
	mulss xmm7, xmm6
	movss uiw, xmm7
	
	; Margins for centering UI in ultrawide ratios
	movss xmm6, uiw
	movss xmm7, renderwf
	subss xmm7, xmm6
	mov eax, 2.0
	movd xmm6, eax
	divss xmm7, xmm6
	movss uw_ui_margin, xmm7
	
	; Change movss in Nep exe to use our calculated aspect ratio
	mov eax, nepbase
	add eax, 1081E1h
	mov byte ptr [eax], 05h
	inc eax
	mov [eax], offset aspect_ratio
	
	; Aspect ratio used by world map
	mov eax, nepbase
	add eax, 5BDC94h
	mov ebx, aspect_ratio
	mov [eax], ebx
	jmp config_parse_done
	
config_parse_done:
	push buf
	call free
	add esp, 4
	
	pop edi
	pop ebx
	pop eax
	ret
load_config_fail:
	push offset open_fail
	call NepFail
LoadConfig endp

end