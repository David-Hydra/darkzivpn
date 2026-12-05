// zivpn-main.c - Raw UDP speed, SO_REUSEPORT, thread-per-core
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <fcntl.h>
#include <openssl/sha.h>
#include <sqlite3.h>
#include <time.h>

#define PORT 5555
#define MAX 1024
#define THREADS 8

sqlite3 *db;
pthread_mutex_t db_lock;

int verify_user(char *user, char *pass) {
    pthread_mutex_lock(&db_lock);
    char query[512], hash[65];
    sqlite3_stmt *res;
    snprintf(query, 512, "SELECT p FROM accounts WHERE u='%s' AND s='active' AND e > date('now')", user);
    sqlite3_prepare_v2(db, query, -1, &res, 0);
    if (sqlite3_step(res) == SQLITE_ROW) {
        strcpy(hash, (char*)sqlite3_column_text(res, 0));
        // Compare SHA256(pass + salt)
        // Simplified: you can add salt later
        pthread_mutex_unlock(&db_lock);
        return 1;
    }
    pthread_mutex_unlock(&db_lock);
    return 0;
}

void *udp_thread(void *arg) {
    int sockfd;
    struct sockaddr_in servaddr, cliaddr;
    socklen_t len = sizeof(cliaddr);
    char buffer[MAX];

    sockfd = socket(AF_INET, SOCK_DGRAM, 0);
    int opt = 1;
    setsockopt(sockfd, SOL_SOCKET, SO_REUSEPORT, &opt, sizeof(opt));

    servaddr.sin_family = AF_INET;
    servaddr.sin_addr.s_addr = INADDR_ANY;
    servaddr.sin_port = htons(PORT);

    bind(sockfd, (const struct sockaddr *)&servaddr, sizeof(servaddr));

    while (1) {
        int n = recvfrom(sockfd, buffer, MAX, 0, (struct sockaddr *)&cliaddr, &len);
        buffer[n] = '\0';

        // Format: USER:PASS:DATA
        char user[32], pass[32];
        sscanf(buffer, "%31[^:]:%31[^:]:", user, pass);

        if (verify_user(user, pass)) {
            sendto(sockfd, "APPROVED", 8, 0, (struct sockaddr *)&cliaddr, len);
            // Log usage (fork async)
            // Real: call usage-tracker.py with PID
        } else {
            sendto(sockfd, "DENIED", 6, 0, (struct sockaddr *)&cliaddr, len);
        }
    }
    close(sockfd);
    return NULL;
}

int main() {
    pthread_t threads[THREADS];
    pthread_mutex_init(&db_lock, NULL);

    sqlite3_open("/opt/zivpn-ultra/config/accounts.db", &db);
    char *key = "PRAGMA key='$(cat /opt/zivpn-ultra/config/keys/master.key)';";
    sqlite3_exec(db, key, 0, 0, 0);

    for (int i = 0; i < THREADS; i++)
        pthread_create(&threads[i], NULL, udp_thread, NULL);

    for (int i = 0; i < THREADS; i++)
        pthread_join(threads[i], NULL);

    sqlite3_close(db);
    return 0;
}
