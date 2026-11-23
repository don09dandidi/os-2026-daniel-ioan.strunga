# Lab 17: Threads Share Memory, and Race (Linux)

Rulat pe vaio (`user@user-VPCEH1L0E`, Ubuntu 22.04, 4 CPU, gcc 11.4), output complet in `output.txt`.
Fisiere: `fire.c` (Part 1, 2 thread-uri), `fire4.c` (Part 2, 4 thread-uri), `lab17_commands.sh`.

## Part 1: shared and racing

Trei rulari `./fire`: 1169613, 1134199, 1156938, niciodata 2000000.

**1. Thread 2 afiseaza la inceput un contor diferit de 0. Ce dovedeste despre memoria celor doua thread-uri?**

Ca thread-urile unui proces au **aceeasi memorie**: `counter` este o singura variabila, nu o copie per
thread. Thread 1 a apucat deja sa o creasca, iar thread 2 vede imediat valoarea, fara niciun mesaj
sau apel intre ele. Pe vaio, in 20 de rulari, thread 2 a vazut o data `345872`; in celelalte 19 a vazut
0, pentru ca thread 2 a ajuns la `printf` inainte ca thread 1 sa inceapa bucla. In Part 2 se vede mai
des: thread 3 si 4 au vazut 3347, 5287, 9096. La procese separate (`fork`), copilul ar avea o copie si
nu ar vedea niciodata modificarile parintelui.

**2. De ce contorul final este mai mic decat 2000000 si diferit la fiecare rulare?**

`counter++` nu este o singura operatie. Compilat (`gcc -S`), devine trei instructiuni:
```
movq  counter(%rip), %rax    # 1. load:  citeste counter din memorie in registru
addq  $1, %rax               # 2. add:   registru + 1
movq  %rax, counter(%rip)    # 3. store: scrie registrul inapoi in memorie
```
Daca thread-ul A citeste 5, iar thread-ul B citeste tot 5 inainte ca A sa scrie, amandoi scriu 6: doua
incrementari, dar contorul creste cu 1, deci una s-a pierdut. Cate pierderi apar depinde de cum se
intercaleaza thread-urile pe cele 4 nuclee (planificator, cache, timing), care difera la fiecare rulare,
de aceea si rezultatul difera.

## Part 2: make it worse, then think

Cu 4 thread-uri (asteptat 4000000): 1183882, 1292095, 1269864, adica se pierd **67-70%** din
incrementari, fata de 41-43% cu 2 thread-uri. Pe 10 rulari: `fire` 1.07-1.37 milioane din 2, `fire4`
1.42-1.85 milioane din 4. Da, pierderea creste: mai multe thread-uri care scriu simultan aceeasi
variabila inseamna mai multe suprapuneri load/store.

**3. Intr-o propozitie: ce idee ar opri pierderile?**

**Excluderea mutuala:** cei trei pasi ai lui `counter++` trebuie sa formeze o sectiune critica in care
intra un singur thread odata, de exemplu cu un lock (`pthread_mutex_lock` / `unlock` in jurul lui
`counter++`) sau facand incrementarea atomica (`__atomic_fetch_add`).
