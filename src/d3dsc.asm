.686
.xmm
.model flat, stdcall

include common.inc
include d3d.inc

.code

option prologue:none
option epilogue:none

; Reference: MegaresolutionNeptunia/idxgiswapchain_wrapper.cpp
occluded_skip		db 0
occluded_probe		dd 0
present_caller_ret	dd ?

Present proc
	push eax
	; Bypass calls that aren't coming from Nep exe - such as Steam overlay calls
	mov eax, [esp+4]
	call IsNepCall
	test eax, eax
	jz present_normal_call
	
	mov eax, [esp+4]
	mov present_ret, eax
	mov just_presented, 1
	mov rssv_call_id, 0
	
	; Occluded-present skip (port of the MegaresolutionNeptunia RAM-climb fix).
	; While the window is occluded/minimized the real Present returns DXGI_STATUS_OCCLUDED
	; and the engine enters its expensive occluded path (~3.3MB/frame climb, eventually
	; device removal). Returning S_OK keeps the engine in normal mode. Probe the real
	; swapchain every 20 frames so rendering resumes as soon as it is visible again.
	; OcclusionSkip toggle: when off, bypass the whole skip mechanism so the real
	; Present always runs (engine's native occluded behavior).
	cmp dword ptr [occ_skip], 0
	je present_real_call
	
	cmp byte ptr [occluded_skip], 0
	je present_real_call
	cmp dword ptr [occluded_probe], 19
	jge present_real_call
	inc dword ptr [occluded_probe]
	pop eax
	cmp byte ptr [occ_report], 0
	jne present_skip_occluded
	xor eax, eax			; S_OK
	ret 12				; this + SyncInterval + Flags (this-on-stack)
	
present_skip_occluded:
	mov eax, 87A0001h		; DXGI_STATUS_OCCLUDED
	ret 12
	
present_real_call:
	mov dword ptr [occluded_probe], 0
	pop eax
	mov eax, [esp]		; engine's real return address
	mov present_caller_ret, eax
	mov dword ptr [esp], offset present_postcall
	jmp sc_present
	
present_normal_call:
	pop eax
	jmp sc_present
	
present_postcall:
	push eax
	cmp eax, 87A0001h		; DXGI_STATUS_OCCLUDED
	jne present_post_not_occluded
	mov byte ptr [occluded_skip], 1
	pop eax
	jmp present_caller_ret
present_post_not_occluded:
	mov byte ptr [occluded_skip], 0
	pop eax
	jmp present_caller_ret
Present endp

backbuf_tex_curr	dd 0
getbuf_ret			dd 0
GetBuffer proc
	push eax
	mov eax, [esp+4]
	call IsNepCall
	test eax, eax
	jz getbuffer_normal_call
	
	mov eax, [esp+12]			; UINT Buffer
	test eax, eax
	jnz getbuffer_normal_call
	mov eax, [esp+20]			; void **ppSurface
	mov backbuf_tex_curr, eax
	mov eax, [esp+4]
	mov getbuf_ret, eax
	pop eax
	mov [esp], getbuffer_postcall
	jmp sc_getbuffer
	
getbuffer_postcall:
	push eax
	mov eax, backbuf_tex_curr	; ptr to ID3D11Texture2D*
	mov eax, [eax]				; ID3D11Texture2D*
	mov backbuf_tex, eax
	pop eax
	jmp getbuf_ret
	
getbuffer_normal_call:
	pop eax
	jmp sc_getbuffer
GetBuffer endp

end