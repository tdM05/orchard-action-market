#!/bin/bash

# the script must be run inside train_scripts folder
# and we check to enforce this
REQUIRED_DIR="train_scripts"
CURRENT_DIR_NAME=${PWD##*/} # This gets the name of the current directory

if [ "$CURRENT_DIR_NAME" != "$REQUIRED_DIR" ]; then
    echo "ERROR: This script must be run from inside the '${REQUIRED_DIR}' directory."
    echo "Your current directory is: ${PWD}"
    echo "Please 'cd train_scripts' and run it again with './run_all_parallel.sh'"
    exit 1
fi

# we'll create a new tmux session to run experiments in parallel
SESSION_NAME="orchard_experiments"

# (Removed LOG_DIR section as we are not redirecting to files)

# --- Fixed Parameters (same as before) ---
test_timesteps=40000
# ... (all other fixed params)

# --- Parameters to Loop Over (same as before) ---
algorithms=("Centralized" "Decentralized")
hidden_dims=(16 256)
lengths=(6 9 12 15)
widths=(6 9 12 15)
num_agents_list=(2 4 7 10)

# --- Clean up old tmux session (perfect as is) ---
tmux has-session -t $SESSION_NAME 2>/dev/null
if [ $? == 0 ]; then
  echo "A tmux session named '$SESSION_NAME' already exists. Killing it for a fresh start."
  tmux kill-session -t $SESSION_NAME
fi
echo "Creating new tmux session named '$SESSION_NAME'"

VENV_ACTIVATE="../bin/activate"
if [ ! -f "$VENV_ACTIVATE" ]; then
    echo "ERROR: Could not find the virtual environment activate script at: $VENV_ACTIVATE"
    exit 1
fi

# --- Loop and Launch Experiments ---
is_first_run=true
for algo in "${algorithms[@]}"; do
  for hidden in "${hidden_dims[@]}"; do
    for i in {0..3}; do
      length=${lengths[$i]}
      width=${widths[$i]}
      num_agents=${num_agents_list[$i]}

      window_name="${algo}-${hidden}h-${length}x${width}-${num_agents}a"
      echo "Launching: ${window_name}"

      PYTHON_CMD="time python3 ../run_experiments.py --algorithm ${algo} --length ${length} --width ${width} --num_agents ${num_agents} --hidden_dim ${hidden} --timesteps ${test_timesteps} --eval_timesteps 10000 --seed 42069 --apple_life 5 --s_target 0.16 --batch_size ${num_agents} --critic_vision 0 --alpha 0.000275 --num_layers 4 --skip 1 --epsilon 0.1 --env_cls 'OrchardEuclideanRewards' --actor_vision 0"
      # Create the full command string to be "typed" into the tmux window
      FULL_TMUX_CMD="source '$VENV_ACTIVATE'; $PYTHON_CMD"

      if [ "$is_first_run" = true ]; then
        tmux new-session -d -s $SESSION_NAME -n "$window_name"
        is_first_run=false
      else
        tmux new-window -t $SESSION_NAME -n "$window_name"
      fi
      sleep 0.5

      # Send the full command string to the new window and press "Enter" (C-m)
      tmux send-keys -t "$SESSION_NAME:$window_name" "$FULL_TMUX_CMD" C-m
    done
  done
done

echo -e "\nAll 16 experiments have been launched in the tmux session '$SESSION_NAME'."
echo "To attach to the session and monitor the runs, use:"
echo "  tmux attach -t $SESSION_NAME"
echo "You will need to manually check each window for the timing results."
