#define _POSIX_C_SOURCE 200809L

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dirent.h>
#include <limits.h>
#include <sys/stat.h>
#include <ctype.h>
#include <unistd.h>
#include <fcntl.h>
#include <errno.h>
#include <sys/wait.h>

/* Paths */

static char theme_dir[PATH_MAX];

static int init_paths(void)
{
    const char *config = getenv("XDG_CONFIG_HOME");
    const char *home = getenv("HOME");
    int length;

    if (config && *config)
        length = snprintf(theme_dir, sizeof(theme_dir),
                          "%s/themes", config);
    else if (home && *home)
        length = snprintf(theme_dir, sizeof(theme_dir),
                          "%s/.config/themes", home);
    else
        return 1;

    return length < 0 || length >= (int)sizeof(theme_dir);
}

/* Theme discovery */

static int list_themes(void)
{
    struct dirent **entries;
    int count = scandir(theme_dir, &entries, NULL, alphasort);

    if (count < 0) {
        perror(theme_dir);
        return 1;
    }

    for (int i = 0; i < count; i++) {
        const char *name = entries[i]->d_name;

        if (name[0] != '.') {
            char path[PATH_MAX];
            struct stat info;
            int length = snprintf(path, sizeof(path),
                "%s/%s/palette.toml", theme_dir, name);

            if (length >= 0 &&
                length < (int)sizeof(path) &&
                stat(path, &info) == 0 &&
                S_ISREG(info.st_mode))
                puts(name);
        }
        free(entries[i]);
    }

    free(entries);
    return 0;
}

/* Configuration: restricted subset of TOML used by these themes. */

#define MAX_SETTINGS 64

typedef struct {
    char key[128];
    char value[512];
} Setting;

typedef struct {
    Setting entries[MAX_SETTINGS];
    size_t count;
} Config;

static char *trim(char *text)
{
    while (isspace((unsigned char)*text))
        text++;

    char *end = text + strlen(text);

    while (end > text && isspace((unsigned char)end[-1]))
        *--end = '\0';

    return text;
}

static int read_config(const char *path, Config *config)
{
    FILE *file = fopen(path, "r");
    if (!file) {
        perror(path);
        return 1;
    }

    char line[1024];
    char section[64] = "";
    unsigned int line_number = 0;

    while (fgets(line, sizeof(line), file)) {
        line_number++;
        if (!strchr(line, '\n') && !feof(file))
            goto invalid;

        char *text = trim(line);
        if (!*text || *text == '#')
            continue;

        size_t length = strlen(text);
        if (*text == '[') {
            if (length < 3 || text[length - 1] != ']')
                goto invalid;
            text[length - 1] = '\0';
            char *name = trim(text + 1);
            if (!*name || strlen(name) >= sizeof(section))
                goto invalid;
            strcpy(section, name);
            continue;
        }

        char *equals = strchr(text, '=');
        if (!equals || config->count >= MAX_SETTINGS)
            goto invalid;

        *equals = '\0';
        char *key = trim(text);
        char *value = trim(equals + 1);
        if (!*key || !*value)
            goto invalid;

        if (*value == '"') {
            size_t n = strlen(value);
            if (n < 2 || value[n - 1] != '"')
                goto invalid;
            value[n - 1] = '\0';
            value++;
        }

        Setting *entry = &config->entries[config->count];
        int n = snprintf(entry->key, sizeof(entry->key),
                         "%s%s%s", section, *section ? "." : "", key);
        if (n < 0 || n >= (int)sizeof(entry->key) ||
            strlen(value) >= sizeof(entry->value))
            goto invalid;

        strcpy(entry->value, value);
        config->count++;
    }

    if (ferror(file)) {
        perror(path);
        fclose(file);
        return 1;
    }
    fclose(file);
    return 0;

invalid:
    fprintf(stderr, "%s:%u: unsupported configuration\n", path, line_number);
    fclose(file);
    return 1;
}

static int load_config(const char *name, Config *config)
{
    char path[PATH_MAX];
    int n;

    if (!*name || strspn(name,
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-")
        != strlen(name)) {
        fprintf(stderr, "Invalid theme name\n");
        return 1;
    }

    n = snprintf(path, sizeof(path), "%s/style.toml", theme_dir);
    if (n < 0 || n >= (int)sizeof(path) || read_config(path, config))
        return 1;

    n = snprintf(path, sizeof(path), "%s/%s/palette.toml", theme_dir, name);
    if (n < 0 || n >= (int)sizeof(path))
        return 1;

    if (read_config(path, config)) return 1;
    if (config->count >= MAX_SETTINGS || strlen(name) >= sizeof(config->entries[0].value)) return 1;
    Setting *entry = &config->entries[config->count++];
    strcpy(entry->key, "theme_id");
    strcpy(entry->value, name);
    return 0;
}

static int show_theme(const char *name)
{
    Config config = {0};
    if (load_config(name, &config))
        return 1;

    for (size_t i = 0; i < config.count; i++)
        printf("%s = %s\n", config.entries[i].key, config.entries[i].value);

    return 0;
}

/* Template rendering */
static const char *get_value(const Config *config, const char *key)
{
    for (size_t i = config->count; i > 0; i--)
        if (strcmp(config->entries[i - 1].key, key) == 0)
            return config->entries[i - 1].value;
    return NULL;
}

static int render_stream(FILE *input, FILE *output, const Config *config)
{
    int c;
    while ((c = fgetc(input)) != EOF) {
        if (c != '{') {
            fputc(c, output);
            continue;
        }
        c = fgetc(input);
        if (c != '{') {
            fputc('{', output);
            if (c != EOF) ungetc(c, input);
            continue;
        }
        char key[128];
        size_t n = 0;
        while ((c = fgetc(input)) != EOF && c != '}') {
            if (n == sizeof(key) - 1) goto invalid;
            key[n++] = (char)c;
        }
        if (c != '}' || fgetc(input) != '}') goto invalid;
        key[n] = '\0';
        char *format = strchr(key, ':');
        if (format) {
            *format++ = '\0';
            format = trim(format);
        }
        const char *value = get_value(config, trim(key));
        if (!value) {
            fprintf(stderr, "Unknown template key: %s\n", trim(key));
            return 1;
        }
        if (!format) fputs(value, output);
        else if (strcmp(format, "rgb") == 0 && value[0] == '#' &&
                 strlen(value) == 7 &&
                 strspn(value + 1, "0123456789abcdefABCDEF") == 6)
            fputs(value + 1, output);
        else if (strcmp(format, "bool") == 0 && strcmp(value, "true") == 0)
            fputs("1", output);
        else if (strcmp(format, "bool") == 0 && strcmp(value, "false") == 0)
            fputs("0", output);
        else {
            fprintf(stderr, "Invalid format or value: %s\n", key);
            return 1;
        }
    }
    if (ferror(input) || fflush(output) == EOF || ferror(output)) {
        fprintf(stderr, "Template input/output error\n");
        return 1;
    }
    return 0;
invalid:
    fprintf(stderr, "Invalid template placeholder\n");
    return 1;
}

static int render_theme(const char *name, const char *path)
{
    Config config = {0};
    if (load_config(name, &config)) return 1;
    FILE *input = path && strcmp(path, "-") ? fopen(path, "r") : stdin;
    if (!input) { perror(path); return 1; }
    int result = render_stream(input, stdout, &config);
    if (input != stdin) fclose(input);
    return result;
}

/* Apply: stage output beside destination, then atomically replace it. */
static int write_atomic(const char *path, FILE *input, const Config *config,
                        const char *literal)
{
    char tmp[PATH_MAX];
    int n = snprintf(tmp, sizeof(tmp), "%s.XXXXXX", path);
    if (n < 0 || n >= (int)sizeof(tmp)) return 1;
    int fd = mkstemp(tmp);
    if (fd < 0) { perror(tmp); return 1; }
    FILE *out = fdopen(fd, "w");
    if (!out) { perror("fdopen"); close(fd); unlink(tmp); return 1; }
    int failed = input ? render_stream(input, out, config) :
                         (fprintf(out, "%s\n", literal) < 0);
    if (fclose(out) == EOF) failed = 1;
    if (!failed && rename(tmp, path) != 0) { perror(path); failed = 1; }
    if (failed) unlink(tmp);
    return failed;
}

static int active_path(char *path, size_t size)
{
    int n = snprintf(path, size, "%s/current", theme_dir);
    return n < 0 || (size_t)n >= size;
}

static int read_current(char *name, size_t size)
{
    char path[PATH_MAX];
    if (active_path(path, sizeof(path))) return 1;
    FILE *in = fopen(path, "r");
    if (!in) { perror(path); return 1; }
    int failed = !fgets(name, (int)size, in);
    fclose(in);
    if (failed) return 1;
    name[strcspn(name, "\r\n")] = '\0';
    return !*name;
}

/* Live appearance: send only validated colour OSCs to PTYs owned by Foot. */
static int append_osc(char *buf, size_t cap, size_t *used, const char *selector,
                      const char *color)
{
    if (!color || color[0] != '#' || strlen(color) != 7 ||
        strspn(color + 1, "0123456789abcdefABCDEF") != 6) return 1;
    int n = snprintf(buf + *used, cap - *used, "\033]%s;%s\033\\", selector, color);
    if (n < 0 || (size_t)n >= cap - *used) return 1;
    *used += (size_t)n;
    return 0;
}

static int digits(const char *s)
{
    return *s && strspn(s, "0123456789") == strlen(s);
}

static int foot_colors(const Config *config)
{
    char payload[2048], selector[32];
    size_t used = 0;
    const char *regular[] = {"colors.surface", "semantic.error", "semantic.success",
        "semantic.warning", "semantic.info", "colors.accent", "semantic.info", "colors.foreground"};
    const char *bright[] = {"colors.muted", "semantic.error", "semantic.success",
        "semantic.warning", "semantic.info", "colors.accent", "semantic.info", "colors.foreground"};
    if (append_osc(payload, sizeof(payload), &used, "10", get_value(config, "colors.foreground")) ||
        append_osc(payload, sizeof(payload), &used, "11", get_value(config, "colors.background")) ||
        append_osc(payload, sizeof(payload), &used, "17", get_value(config, "colors.accent")) ||
        append_osc(payload, sizeof(payload), &used, "19", get_value(config, "colors.background"))) return -1;
    for (int i = 0; i < 16; ++i) {
        snprintf(selector, sizeof(selector), "4;%d", i);
        if (append_osc(payload, sizeof(payload), &used, selector,
                       get_value(config, i < 8 ? regular[i] : bright[i - 8]))) return -1;
    }
    DIR *proc = opendir("/proc");
    if (!proc) return -1;
    int count = 0;
    struct dirent *pid;
    while ((pid = readdir(proc))) {
        if (!digits(pid->d_name)) continue;
        char path[PATH_MAX], procpath[PATH_MAX], exe[PATH_MAX];
        struct stat info;
        snprintf(procpath, sizeof(procpath), "/proc/%s", pid->d_name);
        if (stat(procpath, &info) || info.st_uid != getuid()) continue;
        snprintf(path, sizeof(path), "/proc/%s/exe", pid->d_name);
        ssize_t n = readlink(path, exe, sizeof(exe) - 1);
        if (n < 0) continue;
        exe[n] = '\0';
        const char *name = strrchr(exe, '/');
        if (!name || (strcmp(name + 1, "foot") && strcmp(name + 1, "foot (deleted)"))) continue;
        snprintf(path, sizeof(path), "/proc/%s/fdinfo", pid->d_name);
        DIR *fds = opendir(path);
        if (!fds) continue;
        struct dirent *entry;
        while ((entry = readdir(fds))) {
            if (!digits(entry->d_name)) continue;
            char target[PATH_MAX];
            snprintf(path, sizeof(path), "/proc/%s/fd/%s", pid->d_name, entry->d_name);
            n = readlink(path, target, sizeof(target) - 1);
            if (n < 0) continue;
            target[n] = '\0';
            if (strcmp(target, "/dev/pts/ptmx") && strcmp(target, "/dev/ptmx")) continue;
            snprintf(path, sizeof(path), "/proc/%s/fdinfo/%s", pid->d_name, entry->d_name);
            FILE *file = fopen(path, "r");
            if (!file) continue;
            unsigned index;
            char line[256];
            int found = 0;
            while (fgets(line, sizeof(line), file)) {
                if (sscanf(line, "tty-index: %u", &index) == 1) { found = 1; break; }
            }
            fclose(file);
            if (!found) continue;
            snprintf(path, sizeof(path), "/dev/pts/%u", index);
            int fd = open(path, O_WRONLY | O_NOCTTY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW);
            if (fd < 0) continue;
            if (!fstat(fd, &info) && S_ISCHR(info.st_mode) && info.st_uid == getuid() && isatty(fd)) {
                ssize_t written;
                do { written = write(fd, payload, used); } while (written < 0 && errno == EINTR);
                if (written == (ssize_t)used) ++count;
                else fprintf(stderr, "theme: could not fully update Foot PTY %u\n", index);
            }
            close(fd);
        }
        closedir(fds);
    }
    closedir(proc);
    return count;
}

static int reload_compositor(void)
{
    const char *signature = getenv("MANGO_INSTANCE_SIGNATURE");
    const char *runtime = getenv("XDG_RUNTIME_DIR");
    if ((!signature || !*signature) && (!runtime || !*runtime)) return 1;
    pid_t child = fork();
    if (child < 0) return 1;
    if (!child) {
        if (signature && *signature) {
            execlp("mmsg", "mmsg", "dispatch", "reload_config", (char *)NULL);
        } else {
            /* SSH: let the running desktop use its own session environment. */
            execlp("quickshell", "quickshell", "ipc", "call", "desktop", "reloadCompositor", (char *)NULL);
        }
        _exit(127);
    }
    int status;
    pid_t result;
    do { result = waitpid(child, &status, 0); } while (result < 0 && errno == EINTR);
    return result != child || !WIFEXITED(status) || WEXITSTATUS(status) != 0;
}

/* Stage every generated file before replacing any destination. */
static int apply_theme(const char *name)
{
    Config config = {0};
    if (load_config(name, &config)) return 1;
    const char *wallpaper = get_value(&config, "wallpaper");
    char wallpath[PATH_MAX], current[PATH_MAX];
    if (!wallpaper || !*wallpaper || strspn(wallpaper,
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-") != strlen(wallpaper) ||
        !strcmp(wallpaper, ".") || !strcmp(wallpaper, "..")) {
        fprintf(stderr, "Invalid wallpaper filename\n"); return 1;
    }
    int n = snprintf(wallpath, sizeof(wallpath), "%s/%s/%s", theme_dir, name, wallpaper);
    if (n < 0 || n >= (int)sizeof(wallpath) || access(wallpath, R_OK) ||
        active_path(current, sizeof(current))) { fprintf(stderr, "Missing wallpaper or invalid path\n"); return 1; }

    const struct { const char *source, *target; } files[] = {
        {"mango.conf", "mango/theme.conf"},
        {"foot.ini", "foot/theme.ini"},
        {"starship.toml", "starship.toml"},
        {"hyprlock.conf", "hypr/hyprlock.conf"},
        {"quickshell.json", "themes/active.json"}
    };
    enum { COUNT = sizeof(files) / sizeof(files[0]) };
    char destinations[COUNT][PATH_MAX], staged[COUNT][PATH_MAX] = {{0}};
    int failed = 1;
    for (size_t i = 0; i < COUNT; ++i) {
        char source[PATH_MAX], parent[PATH_MAX];
        int a = snprintf(source, sizeof(source), "%s/templates/%s", theme_dir, files[i].source);
        int b = snprintf(destinations[i], sizeof(destinations[i]), "%s/../%s", theme_dir, files[i].target);
        if (a < 0 || a >= (int)sizeof(source) || b < 0 || b >= (int)sizeof(destinations[i])) goto cleanup;
        strcpy(parent, destinations[i]);
        *strrchr(parent, '/') = '\0';
        if (mkdir(parent, 0755) && access(parent, W_OK)) { perror(parent); goto cleanup; }
        FILE *in = fopen(source, "r");
        if (!in) { perror(source); goto cleanup; }
        char temp[PATH_MAX];
        n = snprintf(temp, sizeof(temp), "%s.XXXXXX", destinations[i]);
        if (n < 0 || n >= (int)sizeof(temp)) { fclose(in); goto cleanup; }
        int fd = mkstemp(temp);
        if (fd < 0) { perror(temp); fclose(in); goto cleanup; }
        strcpy(staged[i], temp);
        FILE *out = fdopen(fd, "w");
        if (!out) { perror("fdopen"); close(fd); fclose(in); goto cleanup; }
        int bad = render_stream(in, out, &config);
        fclose(in);
        if (fclose(out) == EOF) bad = 1;
        if (bad) goto cleanup;
    }
    for (size_t i = 0; i < COUNT; ++i) {
        if (rename(staged[i], destinations[i])) { perror(destinations[i]); goto cleanup; }
        staged[i][0] = '\0';
    }
    if (write_atomic(current, NULL, NULL, name)) goto cleanup;
    if (reload_compositor())
        fprintf(stderr, "theme: files applied, but Mango reload unavailable; use Super+R in Mango\n");
    int terminals = foot_colors(&config);
    if (terminals < 0) fprintf(stderr, "theme: live Foot update unavailable\n");
    printf("Applied theme: %s (Foot terminals updated: %d)\n", name, terminals < 0 ? 0 : terminals);
    failed = 0;
cleanup:
    for (size_t i = 0; i < COUNT; ++i) if (staged[i][0]) unlink(staged[i]);
    return failed;
}

int main(int argc, char *argv[])
{
    if (init_paths()) { fprintf(stderr, "Cannot resolve theme directory\n"); return 1; }
    if (argc == 2 && strcmp(argv[1], "list") == 0) return list_themes();
    if (argc == 3 && strcmp(argv[1], "show") == 0) return show_theme(argv[2]);
    if ((argc == 3 || argc == 4) && strcmp(argv[1], "render") == 0)
        return render_theme(argv[2], argc == 4 ? argv[3] : NULL);
    if (argc == 3 && strcmp(argv[1], "apply") == 0) return apply_theme(argv[2]);
    if (argc == 2 && (!strcmp(argv[1], "current") || !strcmp(argv[1], "reload"))) {
        char name[128];
        if (read_current(name, sizeof(name))) return 1;
        if (!strcmp(argv[1], "reload")) return apply_theme(name);
        puts(name); return 0;
    }
    fprintf(stderr, "Usage: theme list | show NAME | render NAME [FILE] | apply NAME | current | reload\n");
    return 1;
}
