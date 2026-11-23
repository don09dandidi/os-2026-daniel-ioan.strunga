#!/bin/bash
# Lab 18: A User-Level Thread Switch (xv6). Pune fisierele in ~/xv6-riscv, compileaza,
# porneste xv6 in QEMU, ruleaza uthread si scrie output.txt.
cd ~/xv6-riscv || exit 1
cat > user/uthread.c <<'EOF'
#include "kernel/types.h"
#include "user/user.h"

/* Possible states of a thread: */
#define FREE        0x0
#define RUNNING     0x1
#define RUNNABLE    0x2

#define STACK_SIZE  8192
#define MAX_THREAD  4

/* the registers a thread must keep across a switch (callee-saved) */
struct context {
  uint64 ra;    /* 0:  where to continue when this thread runs again */
  uint64 sp;    /* 8:  this thread's own stack */
  uint64 s0;    /* 16 */
  uint64 s1;    /* 24 */
  uint64 s2;    /* 32 */
  uint64 s3;    /* 40 */
  uint64 s4;    /* 48 */
  uint64 s5;    /* 56 */
  uint64 s6;    /* 64 */
  uint64 s7;    /* 72 */
  uint64 s8;    /* 80 */
  uint64 s9;    /* 88 */
  uint64 s10;   /* 96 */
  uint64 s11;   /* 104 */
};

struct thread {
  struct context ctx;                                   /* saved registers */
  char stack[STACK_SIZE] __attribute__((aligned(16)));  /* the thread's own stack */
  int state;                                            /* FREE, RUNNING, RUNNABLE */
};
struct thread all_thread[MAX_THREAD];
struct thread *current_thread;
extern void thread_switch(struct context *old, struct context *new);

void
thread_init(void)
{
  /* main() is thread 0: it will run first */
  current_thread = &all_thread[0];
  current_thread->state = RUNNING;
}

void
thread_schedule(void)
{
  struct thread *t, *next_thread;

  /* find another runnable thread, round robin */
  next_thread = 0;
  t = current_thread + 1;
  for(int i = 0; i < MAX_THREAD; i++){
    if(t >= all_thread + MAX_THREAD)
      t = all_thread;
    if(t->state == RUNNABLE) {
      next_thread = t;
      break;
    }
    t = t + 1;
  }

  if (next_thread == 0) {
    printf("thread_schedule: no runnable threads\n");
    exit(-1);
  }

  if (current_thread != next_thread) {         /* switch threads? */
    next_thread->state = RUNNING;
    t = current_thread;                         /* the old thread */
    current_thread = next_thread;
    thread_switch(&t->ctx, &next_thread->ctx);  /* returns only when t is picked again */
  }
}

void
thread_create(void (*func)())
{
  struct thread *t;

  for (t = all_thread; t < all_thread + MAX_THREAD; t++) {
    if (t->state == FREE) break;
  }
  t->state = RUNNABLE;
  /* the first thread_switch to t "returns" into func, on t's own stack.
     The stack grows down, so sp starts at the END of the array. */
  t->ctx.ra = (uint64)func;
  t->ctx.sp = (uint64)(t->stack + STACK_SIZE);
}

void
thread_yield(void)
{
  current_thread->state = RUNNABLE;
  thread_schedule();
}

volatile int a_started, b_started, c_started;
volatile int a_n, b_n, c_n;

void
thread_a(void)
{
  int i;
  printf("thread_a started\n");
  a_started = 1;
  while(b_started == 0 || c_started == 0)
    thread_yield();

  for (i = 0; i < 100; i++) {
    printf("thread_a %d\n", i);
    a_n += 1;
    thread_yield();
  }
  printf("thread_a: exit after %d\n", a_n);

  current_thread->state = FREE;
  thread_schedule();
}

void
thread_b(void)
{
  int i;
  printf("thread_b started\n");
  b_started = 1;
  while(a_started == 0 || c_started == 0)
    thread_yield();

  for (i = 0; i < 100; i++) {
    printf("thread_b %d\n", i);
    b_n += 1;
    thread_yield();
  }
  printf("thread_b: exit after %d\n", b_n);

  current_thread->state = FREE;
  thread_schedule();
}

void
thread_c(void)
{
  int i;
  printf("thread_c started\n");
  c_started = 1;
  while(a_started == 0 || b_started == 0)
    thread_yield();

  for (i = 0; i < 100; i++) {
    printf("thread_c %d\n", i);
    c_n += 1;
    thread_yield();
  }
  printf("thread_c: exit after %d\n", c_n);

  current_thread->state = FREE;
  thread_schedule();
}

int
main(int argc, char *argv[])
{
  a_started = b_started = c_started = 0;
  a_n = b_n = c_n = 0;
  thread_init();
  thread_create(thread_a);
  thread_create(thread_b);
  thread_create(thread_c);
  current_thread->state = FREE;   /* main is done: only a, b, c remain */
  thread_schedule();
  exit(0);
}
EOF
cat > user/uthread_switch.S <<'EOF'
	.text

	/*
	 * void thread_switch(struct context *old, struct context *new);
	 *   a0 = &old->ctx, a1 = &new->ctx
	 * Save the callee-saved registers of the current thread into *old,
	 * load the ones of the next thread from *new, then ret: ret jumps to
	 * the ra just loaded, i.e. into the next thread.
	 * Same shape as swtch in kernel/swtch.S.
	 */
	.globl thread_switch
thread_switch:
	sd ra, 0(a0)
	sd sp, 8(a0)
	sd s0, 16(a0)
	sd s1, 24(a0)
	sd s2, 32(a0)
	sd s3, 40(a0)
	sd s4, 48(a0)
	sd s5, 56(a0)
	sd s6, 64(a0)
	sd s7, 72(a0)
	sd s8, 80(a0)
	sd s9, 88(a0)
	sd s10, 96(a0)
	sd s11, 104(a0)

	ld ra, 0(a1)
	ld sp, 8(a1)
	ld s0, 16(a1)
	ld s1, 24(a1)
	ld s2, 32(a1)
	ld s3, 40(a1)
	ld s4, 48(a1)
	ld s5, 56(a1)
	ld s6, 64(a1)
	ld s7, 72(a1)
	ld s8, 80(a1)
	ld s9, 88(a1)
	ld s10, 96(a1)
	ld s11, 104(a1)

	ret    /* return to ra: into the next thread */
EOF
# 1.3 Makefile: _uthread in UPROGS + regula proprie (doua fisiere obiect)
grep -q '_uthread' Makefile || sed -i 's|^\t\$U/_zombie\\$|\t$U/_zombie\\\n\t$U/_uthread\\|' Makefile
grep -q '^\$U/_uthread:' Makefile || cat >> Makefile <<'EOF'

$U/_uthread: $U/uthread.o $U/uthread_switch.o $(ULIB) $U/user.ld
	$(LD) $(LDFLAGS) -T $U/user.ld -o $U/_uthread $U/uthread.o $U/uthread_switch.o $(ULIB)
	$(OBJDUMP) -S $U/_uthread > $U/uthread.asm
EOF
{
  echo "===== Makefile ====="
  echo '$ grep -n uthread Makefile'; grep -n uthread Makefile
  echo
  echo "===== build ====="
  echo '$ make fs.img'
  make fs.img 2>&1 | grep -E 'uthread|error|Error' 
  ls -l user/_uthread
  echo
  echo "===== thread_switch in user/uthread.asm ====="
  grep -A3 '<thread_switch>:' user/uthread.asm
  echo
  echo "===== run in QEMU ====="
  echo '$ make qemu   (xv6) $ uthread'
  ( sleep 15; echo uthread; sleep 15; printf '\001x' ) | timeout 120 make qemu 2>&1 | tr -d '\r' | sed -n '/^xv6 kernel is booting/,$p' | grep -v '^QEMU: Terminated'
} > ~/os-lab18-output.txt 2>&1
cat ~/os-lab18-output.txt
