#!/usr/bin/env zsh

source "${0:A:h}/test-helper.zsh"
set +e
typeset -g ASYNC_INIT_DONE=0
source ./async.zsh
set -e

# Sending a job while an earlier result is still unread must not lose that result. In Zsh 5.9 and earlier, `zpty -t` reads a character ahead, so checking the worker with it before writing turned the waiting result into an empty read, which reported the worker as broken.
main() {
	local -a results=()

	callback() {
		results+=("$1:$2:$3")
	}

	async_start_worker pending_worker
	async_job pending_worker print -r -- one
	sleep 0.5  # until it is done, its result unread
	async_job pending_worker print -r -- two

	local i
	for (( i = 0; i < 50 && $#results < 2; i++ )); do
		async_process_results pending_worker callback || true
		sleep 0.1
	done
	async_stop_worker pending_worker

	assert_equal "print:0:one print:0:two" "${results[*]}" "results waiting when a job is sent should all be delivered"

	# A worker that is gone is still reported when a job is sent to it
	local -a errors=()
	callback() {
		errors+=("$1:$2")
	}
	async_start_worker gone_worker
	async_register_callback gone_worker callback
	zpty -d gone_worker
	async_job gone_worker print -r -- three || true
	async_unregister_callback gone_worker

	assert_equal "[async]:3" "${errors[*]}" "a job sent to a worker that is gone should report it"

	print -- "async-pending-result tests passed"
}

main "$@"
