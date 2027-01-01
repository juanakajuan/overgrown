#!/usr/bin/env bash
set -euo pipefail

# Verification harness for Overgrown (Godot 4.8).
# Isolates XDG_DATA_HOME per run, tracks started PIDs for safe cleanup,
# and keeps evidence separate from scratch state.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
SCRATCH_BASE="/tmp/overgrown-verify-scratch"
EVIDENCE_BASE="/tmp/overgrown-verify-evidence"

usage() {
	cat <<'EOF'
Usage:
  verify-overgrown.sh doctor
  verify-overgrown.sh check [--run-id ID] [--evidence-dir DIR]
  verify-overgrown.sh title-shots [--run-id ID] [--evidence-dir DIR]
  verify-overgrown.sh preview-check [--mode standalone|inplace] [--render] [--run-id ID] [--evidence-dir DIR]
  verify-overgrown.sh preview-shot --out FILE [--run-id ID] [--evidence-dir DIR] [-- <preview-flags...>]
  verify-overgrown.sh preview-batch --shots-file FILE [--run-id ID] [--evidence-dir DIR]
  verify-overgrown.sh demo [--render] [--run-id ID] [--evidence-dir DIR] [-- <demo-flags...>]
  verify-overgrown.sh campaign [--strategy cheap|solo|crew] [--seed N] [--hz N] [--run-id ID] [--evidence-dir DIR]
  verify-overgrown.sh campaign-matrix [--strategies "cheap solo crew"] [--seeds "1 2 3"] [--hz N] [--jobs N] [--run-id ID] [--evidence-dir DIR]
  verify-overgrown.sh cleanup --run-id ID

Notes:
  - Scratch state (isolated XDG_DATA_HOME, PID file) lives in /tmp/overgrown-verify-scratch/<run-id>.
  - Proof artifacts (logs, screenshots, exit status) live in /tmp/overgrown-verify-evidence/<run-id>
    (or --evidence-dir) and are NEVER deleted by cleanup.
EOF
}

cmd_doctor() {
	local ok=0
	echo "repo_root=$REPO_ROOT"
	echo "git_head=$(git -C "$REPO_ROOT" rev-parse --short HEAD 2>/dev/null || echo unknown)"
	echo "git_branch=$(git -C "$REPO_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"

	if command -v godot >/dev/null 2>&1; then
		echo "godot=$(command -v godot) ($(godot --version 2>&1 | head -n1))"
	else
		echo "ERROR: godot not found on PATH" >&2
		ok=1
	fi

	if [ -f "$REPO_ROOT/project.godot" ]; then
		echo "project_godot=ok"
	else
		echo "ERROR: project.godot missing at $REPO_ROOT" >&2
		ok=1
	fi

	if [ -d "$REPO_ROOT/.godot/imported" ]; then
		local count
		count=$(find "$REPO_ROOT/.godot/imported" -maxdepth 1 -type f | wc -l)
		echo "import_cache=ok ($count files)"
	else
		echo "ERROR: .godot/imported missing; run: sh tools/setup.sh" >&2
		ok=1
	fi

	if [ -f "$REPO_ROOT/assets/models/tree/tree.glb" ]; then
		echo "tree_model=ok"
	else
		echo "ERROR: assets/models/tree/tree.glb missing; run: sh tools/setup.sh" >&2
		ok=1
	fi

	if command -v gamescope >/dev/null 2>&1; then
		echo "gamescope=$(command -v gamescope) (headless visual capture available)"
	else
		echo "gamescope=missing (headless logic checks work; visual capture requires gamescope or a desktop display)"
	fi

	return "$ok"
}

init_run() {
	local run_id="$1"
	local evidence_dir="$2"
	SCRATCH_DIR="$SCRATCH_BASE/$run_id"
	DATA_DIR="$SCRATCH_DIR/xdg_data"
	PID_FILE="$SCRATCH_DIR/pids"
	EVIDENCE_DIR="$evidence_dir"
	mkdir -p "$DATA_DIR" "$EVIDENCE_DIR"
	: > "$PID_FILE"
}

run_tracked() {
	local log_file="$1"
	shift
	local status=0
	(
		cd "$REPO_ROOT"
		export XDG_DATA_HOME="$DATA_DIR"
		"$@"
	) >"$log_file" 2>&1 &
	local pid=$!
	echo "$pid" >> "$PID_FILE"
	if wait "$pid"; then
		status=0
	else
		status=$?
	fi
	return "$status"
}

cmd_cleanup() {
	local run_id=""
	while [ $# -gt 0 ]; do
		case "$1" in
			--run-id) run_id="$2"; shift 2 ;;
			*) echo "Unknown cleanup arg: $1" >&2; return 2 ;;
		esac
	done
	if [ -z "$run_id" ]; then
		echo "cleanup requires --run-id ID" >&2
		return 2
	fi
	local scratch_dir="$SCRATCH_BASE/$run_id"
	if [ ! -d "$scratch_dir" ]; then
		echo "cleanup: nothing to remove at $scratch_dir"
		return 0
	fi
	if [ -f "$scratch_dir/pids" ]; then
		while IFS= read -r pid; do
			[ -n "$pid" ] || continue
			if kill -0 "$pid" 2>/dev/null; then
				kill -TERM "$pid" 2>/dev/null || true
				sleep 0.5
				kill -KILL "$pid" 2>/dev/null || true
			fi
		done < "$scratch_dir/pids"
	fi
	rm -rf "$scratch_dir"
	echo "cleanup: removed scratch $scratch_dir (evidence untouched)"
}

main() {
	if [ $# -lt 1 ]; then
		usage >&2
		exit 2
	fi
	local sub="$1"
	shift

	if [ "$sub" = "doctor" ]; then
		cmd_doctor
		exit $?
	fi
	if [ "$sub" = "cleanup" ]; then
		cmd_cleanup "$@"
		exit $?
	fi

	local run_id="run-$(date +%Y%m%d-%H%M%S)-$$"
	local evidence_dir=""
	local mode="standalone"
	local render=0
	local out_file=""
	local shots_file=""
	local strategy="cheap"
	local seed="1"
	local hz="60"
	local strategies="cheap solo crew"
	local seeds="1 2 3"
	local jobs="9"
	local extra_args=()

	while [ $# -gt 0 ]; do
		case "$1" in
			--run-id) run_id="$2"; shift 2 ;;
			--evidence-dir) evidence_dir="$2"; shift 2 ;;
			--mode) mode="$2"; shift 2 ;;
			--render) render=1; shift ;;
			--out) out_file="$2"; shift 2 ;;
			--shots-file) shots_file="$2"; shift 2 ;;
			--strategy) strategy="$2"; shift 2 ;;
			--seed) seed="$2"; shift 2 ;;
			--hz) hz="$2"; shift 2 ;;
			--strategies) strategies="$2"; shift 2 ;;
			--seeds) seeds="$2"; shift 2 ;;
			--jobs) jobs="$2"; shift 2 ;;
			--) shift; extra_args=("$@"); break ;;
			*) echo "Unknown arg: $1" >&2; usage >&2; exit 2 ;;
		esac
	done

	if [ -z "$evidence_dir" ]; then
		evidence_dir="$EVIDENCE_BASE/$run_id"
	fi
	init_run "$run_id" "$evidence_dir"

	local log_file="$EVIDENCE_DIR/$sub.log"
	local exit_code=0

	case "$sub" in
		check)
			run_tracked "$log_file" \
				godot --headless --audio-driver Dummy --path . --fixed-fps 60 -- --check || exit_code=$?
			;;
		title-shots)
			# The game's title fixture overwrites slots and ignores PNG write errors.
			local shots
			shots=$(mktemp -d "$SCRATCH_DIR/title.XXXXXX")
			run_tracked "$log_file" \
				gamescope --backend headless -W 1600 -H 900 -w 1600 -h 900 -- \
				godot --display-driver x11 --audio-driver Dummy --fixed-fps 30 --path . -- \
				"--title-shots=$shots" || exit_code=$?
			for frame in title_screen save_slots delete_confirm settings_return_to_title; do
				if [[ -s "$shots/$frame.png" ]]; then
					mv "$shots/$frame.png" "$EVIDENCE_DIR/" || exit_code=1
				else
					echo "Missing title capture: $frame.png" >> "$log_file"
					exit_code=1
				fi
			done
			;;
		preview-check)
			local user_args=(--check-preview)
			if [ "$mode" = "standalone" ]; then
				user_args=(--preview --check-preview)
			elif [ "$mode" != "inplace" ]; then
				echo "Invalid --mode: $mode (use standalone or inplace)" >&2
				exit 2
			fi
			if [ "$render" -eq 1 ]; then
				user_args+=("--out=$EVIDENCE_DIR")
				run_tracked "$log_file" \
					gamescope --backend headless -W 1600 -H 900 -w 1600 -h 900 -- \
					godot --display-driver x11 --audio-driver Dummy --fixed-fps 30 --path . -- "${user_args[@]}" || exit_code=$?
			else
				run_tracked "$log_file" \
					godot --headless --audio-driver Dummy --fixed-fps 60 --path . -- "${user_args[@]}" || exit_code=$?
			fi
			;;
		preview-shot)
			if [ -z "$out_file" ]; then
				out_file="$EVIDENCE_DIR/preview.png"
			fi
			case "$out_file" in
				/*) ;;
				*) out_file="$EVIDENCE_DIR/$out_file" ;;
			esac
			mkdir -p "$(dirname "$out_file")"
			run_tracked "$log_file" \
				gamescope --backend headless -W 1600 -H 900 -w 1600 -h 900 -- \
				godot --display-driver x11 --audio-driver Dummy --fixed-fps 30 --path . -- \
				--preview "${extra_args[@]}" "--screenshot=$out_file" || exit_code=$?
			;;
		preview-batch)
			if [ -z "$shots_file" ] || [ ! -f "$shots_file" ]; then
				echo "preview-batch requires --shots-file FILE" >&2
				exit 2
			fi
			run_tracked "$log_file" \
				gamescope --backend headless -W 1600 -H 900 -w 1600 -h 900 -- \
				godot --display-driver x11 --audio-driver Dummy --fixed-fps 30 --path . -- \
				--preview "--shots-file=$shots_file" || exit_code=$?
			;;
		demo)
			if [ "$render" -eq 1 ]; then
				run_tracked "$log_file" \
					gamescope --backend headless -W 1600 -H 900 -w 1600 -h 900 -- \
					godot --display-driver x11 --audio-driver Dummy --fixed-fps 30 --path . -- \
					--demo "--out=$EVIDENCE_DIR" "${extra_args[@]}" || exit_code=$?
			else
				run_tracked "$log_file" \
					godot --headless --audio-driver Dummy --fixed-fps 30 --path . -- \
					--demo "--out=$EVIDENCE_DIR" "${extra_args[@]}" || exit_code=$?
			fi
			;;
		campaign)
			local camp_args=(--campaign "--strategy=$strategy" "--seed=$seed")
			if [ "$hz" != "60" ]; then
				camp_args+=("--hz=$hz")
			fi
			run_tracked "$log_file" \
				godot --headless --audio-driver Dummy --fixed-fps "$hz" --path . -- \
				"${camp_args[@]}" || exit_code=$?
			;;
		campaign-matrix)
			local pids=()
			local labels=()
			local running=0
			for st in $strategies; do
				for sd in $seeds; do
					local cell_data="$SCRATCH_DIR/xdg_${st}_${sd}"
					local cell_log="$EVIDENCE_DIR/campaign_${st}_${sd}.log"
					mkdir -p "$cell_data"
					local cell_args=(--campaign "--strategy=$st" "--seed=$sd")
					if [ "$hz" != "60" ]; then
						cell_args+=("--hz=$hz")
					fi
					(
						cd "$REPO_ROOT"
						export XDG_DATA_HOME="$cell_data"
						godot --headless --audio-driver Dummy --fixed-fps "$hz" --path . -- "${cell_args[@]}"
					) >"$cell_log" 2>&1 &
					local cpid=$!
					echo "$cpid" >> "$PID_FILE"
					pids+=("$cpid")
					labels+=("${st}:${sd}")
					running=$((running + 1))
					if [ "$running" -ge "$jobs" ]; then
						wait -n || exit_code=1
						running=$((running - 1))
					fi
				done
			done
			for idx in "${!pids[@]}"; do
				if ! wait "${pids[$idx]}"; then
					exit_code=1
				fi
			done
			: > "$log_file"
			for st in $strategies; do
				for sd in $seeds; do
					grep -E "^RESULT " "$EVIDENCE_DIR/campaign_${st}_${sd}.log" >> "$log_file" || true
				done
			done
			cat "$log_file"
			;;
		*)
			echo "Unknown subcommand: $sub" >&2
			usage >&2
			exit 2
			;;
	esac

	printf 'run_id=%s\nsubcommand=%s\nexit_code=%s\nlog=%s\nevidence_dir=%s\nscratch_dir=%s\n' \
		"$run_id" "$sub" "$exit_code" "$log_file" "$EVIDENCE_DIR" "$SCRATCH_DIR" | tee "$EVIDENCE_DIR/meta.txt"

	exit "$exit_code"
}

main "$@"
