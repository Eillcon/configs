#define _GNU_SOURCE
#include <sys/file.h>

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

    return length < 0 || length >= (int)sizeof(theme_dir) || theme_dir[0] != '/';
}

static int valid_name(const char *name)
{
    return *name && strlen(name) <= NAME_MAX &&
        strspn(name, "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-") == strlen(name);
}

static int regular_file(const char *path)
{
    struct stat st;
    return !lstat(path, &st) && S_ISREG(st.st_mode) && st.st_size > 0;
}

static int directory(const char *path)
{
    struct stat st;
    return !lstat(path, &st) && S_ISDIR(st.st_mode);
}

/* Theme discovery */

static int list_themes(void)
{
    if (!directory(theme_dir)) return 1;
    struct dirent **entries;
    int count = scandir(theme_dir, &entries, NULL, alphasort);

    if (count < 0) {
        perror(theme_dir);
        return 1;
    }

    for (int i = 0; i < count; i++) {
        const char *name = entries[i]->d_name;

        if (valid_name(name)) {
            char path[PATH_MAX];
            int length = snprintf(path, sizeof(path), "%s/%s", theme_dir, name);
            if (length >= 0 && length < (int)sizeof(path) && directory(path)) {
                length = snprintf(path, sizeof(path), "%s/%s/palette.toml", theme_dir, name);
                if (length >= 0 && length < (int)sizeof(path) && regular_file(path))
                    puts(name);
            }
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

/* The templates interpolate values directly. Allow only a common safe subset
 * of text for JSON, Hyprlock and Foot. Escaped TOML strings are unsupported. */
static int valid_setting(const Setting *entry, int palette, int quoted)
{
    const char *key = entry->key, *v = entry->value;
    if (!*v) return 0;
    if (palette && (!strncmp(key, "colors.", 7) || !strncmp(key, "semantic.", 9)))
        return quoted && v[0] == '#' && strlen(v) == 7 &&
            strspn(v + 1, "0123456789abcdefABCDEF") == 6;
    if (palette && !strcmp(key, "wallpaper"))
        return quoted && strcmp(v, ".") && strcmp(v, "..") &&
            strspn(v, "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-") == strlen(v);
    if (palette ? !strcmp(key, "name") :
        (!strcmp(key, "typography.interface_font") || !strcmp(key, "typography.monospace_font"))) {
        if (!quoted || strspn(v, " ") == strlen(v) || strpbrk(v, "\"\\:{}#$")) return 0;
        for (const unsigned char *p = (const unsigned char *)v; *p; ++p)
            if (iscntrl(*p)) return 0;
        return 1;
    }
    if (palette || quoted) return 0;
    if (!strcmp(key, "effects.blur") || !strcmp(key, "effects.shadows") ||
        !strcmp(key, "animations.enabled"))
        return !strcmp(v, "true") || !strcmp(v, "false");
    if (!strcmp(key, "effects.background_opacity")) {
        if (*v != '0' && *v != '1') return 0;
        if (!v[1]) return 1;
        return v[1] == '.' && v[2] && strspn(v + 2, *v == '1' ? "0" : "0123456789") == strlen(v + 2);
    }
    if ((v[0] == '0' && v[1]) || strspn(v, "0123456789") != strlen(v) ||
        strtol(v, NULL, 10) > INT_MAX) return 0;
    if (!strcmp(key, "typography.interface_size") || !strcmp(key, "typography.terminal_size") ||
        !strcmp(key, "typography.editor_size")) return *v != '0';
    return !strcmp(key, "geometry.gap") || !strcmp(key, "geometry.padding") ||
        !strcmp(key, "geometry.corner_radius") || !strcmp(key, "geometry.border_width") ||
        !strcmp(key, "effects.lock_blur_passes") || !strcmp(key, "animations.duration_ms");
}

static int read_config(const char *path, Config *config, int palette)
{
    if (!regular_file(path)) {
        fprintf(stderr, "Missing or invalid configuration: %s\n", path);
        return 1;
    }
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

        int quoted = *value == '"';
        if (quoted) {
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
        if (!valid_setting(entry, palette, quoted)) goto invalid;
        for (size_t i = 0; i < config->count; ++i)
            if (!strcmp(entry->key, config->entries[i].key)) goto invalid;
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

    if (!directory(theme_dir) || !valid_name(name)) {
        fprintf(stderr, "Invalid theme name\n");
        return 1;
    }

    n = snprintf(path, sizeof(path), "%s/style.toml", theme_dir);
    if (n < 0 || n >= (int)sizeof(path) || read_config(path, config, 0))
        return 1;

    n = snprintf(path, sizeof(path), "%s/%s", theme_dir, name);
    if (n < 0 || n >= (int)sizeof(path) || !directory(path)) {
        fprintf(stderr, "Missing or invalid theme directory: %s\n", name);
        return 1;
    }
    n = snprintf(path, sizeof(path), "%s/%s/palette.toml", theme_dir, name);
    if (n < 0 || n >= (int)sizeof(path))
        return 1;

    if (read_config(path, config, 1)) return 1;
    if (config->count >= MAX_SETTINGS) {
        fprintf(stderr, "Too many theme settings (maximum %d)\n", MAX_SETTINGS - 1);
        return 1;
    }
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
        if (!c) goto invalid;
        if (c != '{') {
            fputc(c, output);
            continue;
        }
        c = fgetc(input);
        if (!c) goto invalid;
        if (c != '{') {
            fputc('{', output);
            if (c != EOF) ungetc(c, input);
            continue;
        }
        char key[128];
        size_t n = 0;
        while ((c = fgetc(input)) != EOF && c != '}') {
            if (!c || n == sizeof(key) - 1) goto invalid;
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
        else if (strcmp(format, "rgbcsv") == 0 && value[0] == '#' &&
                 strlen(value) == 7 &&
                 strspn(value + 1, "0123456789abcdefABCDEF") == 6) {
            unsigned long rgb = strtoul(value + 1, NULL, 16);
            fprintf(output, "%lu, %lu, %lu", (rgb >> 16) & 255UL,
                    (rgb >> 8) & 255UL, rgb & 255UL);
        }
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

static int active_path(char *path, size_t size)
{
    int n = snprintf(path, size, "%s/current", theme_dir);
    return n < 0 || (size_t)n >= size;
}

static int read_current(char *name, size_t size)
{
    char path[PATH_MAX];
    if (active_path(path, sizeof(path))) return 1;
    if (!regular_file(path)) return 1;
    FILE *in = fopen(path, "r");
    if (!in) { perror(path); return 1; }
    size_t length = fread(name, 1, size, in);
    int failed = ferror(in) || length == size || memchr(name, '\0', length);
    fclose(in);
    if (failed) return 1;
    if (length && name[length - 1] == '\n') --length;
    name[length] = '\0';
    return !valid_name(name);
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

/* Exchange keeps the old inode at the temporary path until every output
 * has been published. Roll back reported errors, including a failed current
 * update. The set of files is not crash-atomic across multiple renames. */
typedef struct {
    char target[PATH_MAX];
    char staged[PATH_MAX];
    int existed;
} Output;

static int stage(Output *file, const char *target, const char *source,
                 const Config *config, const char *name)
{
    char path[PATH_MAX];
    int n = snprintf(file->target, sizeof(file->target), "%s/../%s", theme_dir, target);
    if (n < 0 || n >= (int)sizeof(file->target)) return 1;
    strcpy(path, file->target);
    *strrchr(path, '/') = '\0';
    if ((mkdir(path, 0755) && errno != EEXIST) || !directory(path)) return 1;
    struct stat st;
    file->existed = !lstat(file->target, &st);
    if (file->existed ? !S_ISREG(st.st_mode) : errno != ENOENT) return 1;

    n = snprintf(path, sizeof(path), "%s.XXXXXX", file->target);
    if (n < 0 || n >= (int)sizeof(path)) return 1;
    int fd = mkstemp(path);
    if (fd < 0) { perror(path); return 1; }
    strcpy(file->staged, path);
    FILE *out = fdopen(fd, "w");
    if (!out) { perror("fdopen"); close(fd); return 1; }
    int failed = 1;
    if (source) {
        n = snprintf(path, sizeof(path), "%s/templates/%s", theme_dir, source);
        if (n >= 0 && n < (int)sizeof(path) && regular_file(path)) {
            FILE *in = fopen(path, "r");
            if (in) {
                failed = render_stream(in, out, config);
                fclose(in);
            }
        }
    } else {
        failed = fprintf(out, "%s\n", name) < 0;
    }
    if (fclose(out) == EOF) failed = 1;
    return failed;
}

static int publish(Output *files, size_t count)
{
    size_t i = 0;
    for (; i < count; ++i) {
        Output *f = &files[i];
        if (renameat2(AT_FDCWD, f->staged, AT_FDCWD, f->target,
                      f->existed ? RENAME_EXCHANGE : RENAME_NOREPLACE)) {
            perror(f->target);
            break;
        }
        if (!f->existed) f->staged[0] = '\0';
    }
    if (i == count) return 0;
    while (i > 0) {
        Output *f = &files[--i];
        if (f->existed ? rename(f->staged, f->target) : unlink(f->target)) {
            perror(f->target);
            fprintf(stderr, "theme: rollback failed for %s", f->target);
            if (f->existed) fprintf(stderr, ", original saved at %s", f->staged);
            fputc('\n', stderr);
        }
        f->staged[0] = '\0';
    }
    return 1;
}

/* Check the complete path length before appending either suffix. */
static int yazi_theme_enabled(void)
{
    char path[PATH_MAX];
    static const char suffix[] = "/../yazi/.configs-theme";
    size_t len = strlen(theme_dir);
    if (len > sizeof(path) - sizeof(suffix)) return 0;
    memcpy(path, theme_dir, len);
    memcpy(path + len, "/../yazi", sizeof("/../yazi"));
    if (!directory(path)) return 0;
    memcpy(path + len, suffix, sizeof(suffix));
    return regular_file(path);
}

/* Zed owns its settings. Generate only a dedicated theme, explicitly enabled
 * by a marker in a real, existing theme directory. Never follow symlink parents. */
static int zed_theme_enabled(void)
{
    char path[PATH_MAX];
    int n = snprintf(path, sizeof(path), "%s/../zed", theme_dir);
    if (n < 0 || n >= (int)sizeof(path) || !directory(path)) return 0;
    n = snprintf(path, sizeof(path), "%s/../zed/themes", theme_dir);
    if (n < 0 || n >= (int)sizeof(path) || !directory(path)) return 0;
    n = snprintf(path, sizeof(path), "%s/../zed/themes/.configs-theme", theme_dir);
    return n >= 0 && n < (int)sizeof(path) && regular_file(path);
}

static int apply_theme(const char *name)
{
    Config config = {0};
    if (load_config(name, &config)) return 1;
    const char *wallpaper = get_value(&config, "wallpaper");
    char path[PATH_MAX];
    int n = snprintf(path, sizeof(path), "%s/%s/%s", theme_dir, name, wallpaper ? wallpaper : "");
    if (n < 0 || n >= (int)sizeof(path) || !regular_file(path) || access(path, R_OK)) {
        fprintf(stderr, "Missing wallpaper or invalid path\n");
        return 1;
    }
    n = snprintf(path, sizeof(path), "%s/templates", theme_dir);
    if (n < 0 || n >= (int)sizeof(path) || !directory(path)) {
        fprintf(stderr, "Missing or invalid template directory\n");
        return 1;
    }
    const struct { const char *source, *target; } files[] = {
        {"mango.conf", "mango/theme.conf"},
        {"foot.ini", "foot/theme.ini"},
        {"starship.toml", "starship.toml"},
        {"hyprlock.conf", "hypr/hyprlock.conf"},
        {"quickshell.json", "themes/active.json"},
        {"yazi.toml", "yazi/theme.toml"},
        {"zed.json", "zed/themes/configs-desktop.json"},
        {"gtk3.css", "themes/gtk3.css"},
        {"gtk4.css", "themes/gtk4.css"},
        {"qt6ct.conf", "themes/qt6ct.conf"},
        {"brave.json", "themes/.brave-theme/manifest.json"},
        {NULL, "themes/current"}
    };
    enum { COUNT = sizeof(files) / sizeof(files[0]) };
    Output outputs[COUNT] = {0};
    size_t count = 0;
    int failed = 1;
    int yazi_enabled = yazi_theme_enabled();
    int zed_enabled = zed_theme_enabled();
    for (size_t i = 0; i < COUNT; ++i) {
        if (!yazi_enabled && !strcmp(files[i].target, "yazi/theme.toml")) continue;
        if (!zed_enabled && !strcmp(files[i].target, "zed/themes/configs-desktop.json")) continue;
        if (stage(&outputs[count++], files[i].target, files[i].source, &config, name)) {
            fprintf(stderr, "theme: could not stage %s\n", files[i].target);
            goto cleanup;
        }
    }
    failed = publish(outputs, count);
cleanup:
    for (size_t i = 0; i < COUNT; ++i)
        if (outputs[i].staged[0] && unlink(outputs[i].staged)) perror(outputs[i].staged);
    if (failed) return 1;
    const char *offline = getenv("THEME_OFFLINE");
    if (offline && !strcmp(offline, "1")) {
        printf("Applied theme: %s (offline)\n", name);
        return 0;
    }
    if (reload_compositor())
        fprintf(stderr, "theme: files applied, but Mango reload unavailable; use Super+Ctrl+R in Mango\n");
    int terminals = foot_colors(&config);
    if (terminals < 0) fprintf(stderr, "theme: live Foot update unavailable\n");
    printf("Applied theme: %s (Foot terminals updated: %d)\n", name, terminals < 0 ? 0 : terminals);
    return 0;
}

/* Lock before reading current so a waiting reload cannot undo an apply. */
static int select_theme(const char *name)
{
    int fd = open(theme_dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) { perror(theme_dir); return 1; }
    int failed = 1;
    char current[NAME_MAX + 2];
    if (flock(fd, LOCK_EX)) perror("theme lock");
    else if (name) failed = apply_theme(name);
    else if (read_current(current, sizeof(current))) fprintf(stderr, "Missing or invalid current theme\n");
    else failed = apply_theme(current);
    close(fd);
    return failed;
}

int main(int argc, char *argv[])
{
    if (init_paths()) { fprintf(stderr, "Cannot resolve theme directory\n"); return 1; }
    if (argc == 2 && strcmp(argv[1], "list") == 0) return list_themes();
    if (argc == 3 && strcmp(argv[1], "show") == 0) return show_theme(argv[2]);
    if ((argc == 3 || argc == 4) && strcmp(argv[1], "render") == 0)
        return render_theme(argv[2], argc == 4 ? argv[3] : NULL);
    if (argc == 3 && strcmp(argv[1], "apply") == 0) return select_theme(argv[2]);
    if (argc == 2 && !strcmp(argv[1], "reload")) return select_theme(NULL);
    if (argc == 2 && !strcmp(argv[1], "current")) {
        char name[NAME_MAX + 2];
        if (read_current(name, sizeof(name))) return 1;
        puts(name); return 0;
    }
    fprintf(stderr, "Usage: theme list | show NAME | render NAME [FILE] | apply NAME | current | reload\n");
    return 1;
}
