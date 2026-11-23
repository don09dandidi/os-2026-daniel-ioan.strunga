#!/bin/bash
# Lab 17: Threads Share Memory, and Race (Linux). Ruleaza tot laboratorul si scrie output.txt.
mkdir -p ~/os-lab17 && cd ~/os-lab17
cat > fire.c <<'EOF'
/* fire.c - two threads of one process share the same memory.
 * Both add to the same counter, a million times each, WITHOUT a lock.
 * Build: gcc -Wall -Wextra -pthread -o fire fire.c   Run: ./fire
 */
#include <stdio.h>
#include <pthread.h>

#define N 1000000

long counter = 0;               /* one variable, shared by both threads */

void *work(void *arg) {
    long id = (long)arg;
    printf("thread %ld sees counter = %ld\n", id, counter);
    for (int i = 0; i < N; i++)
        counter++;              /* NOT atomic: read, add, write */
    return NULL;
}

int main(void) {
    pthread_t a, b;
    pthread_create(&a, NULL, work, (void *)1);
    pthread_create(&b, NULL, work, (void *)2);
    pthread_join(a, NULL);
    pthread_join(b, NULL);
    printf("expected: %d\n", 2 * N);
    printf("counter: %ld (lost updates: the race)\n", counter);
    return 0;
}
EOF
cat > fire4.c <<'EOF'
/* fire4.c - Part 2: the same race with FOUR threads.
 * Build: gcc -Wall -Wextra -pthread -o fire4 fire4.c   Run: ./fire4
 */
#include <stdio.h>
#include <pthread.h>

#define N 1000000
#define THREADS 4

long counter = 0;               /* one variable, shared by all four threads */

void *work(void *arg) {
    long id = (long)arg;
    printf("thread %ld sees counter = %ld\n", id, counter);
    for (int i = 0; i < N; i++)
        counter++;              /* NOT atomic: read, add, write */
    return NULL;
}

int main(void) {
    pthread_t t[THREADS];
    for (long i = 0; i < THREADS; i++)
        pthread_create(&t[i], NULL, work, (void *)(i + 1));
    for (int i = 0; i < THREADS; i++)
        pthread_join(t[i], NULL);
    long expected = (long)THREADS * N;
    printf("expected: %ld\n", expected);
    printf("counter: %ld (lost: %ld = %.1f%%)\n", counter, expected - counter,
           100.0 * (expected - counter) / expected);
    return 0;
}
EOF
{
  echo "===== system ====="
  echo "$ uname -a"; uname -a
  echo "$ nproc"; nproc
  echo "$ gcc --version | head -1"; gcc --version | head -1
  echo
  echo "===== PART 1: fire (2 threads) ====="
  echo '$ gcc -Wall -Wextra -pthread -o fire fire.c'
  gcc -Wall -Wextra -pthread -o fire fire.c 2>&1
  for i in 1 2 3; do echo '$ ./fire'; ./fire; done
  echo
  echo "===== PART 2: fire4 (4 threads) ====="
  echo '$ gcc -Wall -Wextra -pthread -o fire4 fire4.c'
  gcc -Wall -Wextra -pthread -o fire4 fire4.c 2>&1
  for i in 1 2 3; do echo '$ ./fire4'; ./fire4; done
  echo
  echo "===== Part 1 Observe: what thread 2 sees at its start, 20 runs ====="
  echo '$ for i in $(seq 20); do ./fire | grep "thread 2"; done | sort | uniq -c'
  for i in $(seq 20); do ./fire | grep "thread 2"; done | sort | uniq -c | sort -rn
  echo
  echo "===== 2 vs 4 threads: final counter over 10 runs ====="
  for prog in fire fire4; do
    printf '%s:' "$prog"
    for i in $(seq 10); do printf ' %s' "$(./$prog | tail -1 | awk '{print $2}')"; done
    echo
  done
  echo
  echo "===== counter++ in assembly (gcc -S, no -O) ====="
  echo '$ gcc -pthread -S -o - fire.c | grep -B1 -A3 "addq\s*\$1"'
  gcc -pthread -S -o - fire.c | grep -B1 -A3 'addq\s*\$1' | head -6
} > output.txt 2>&1
cat output.txt
