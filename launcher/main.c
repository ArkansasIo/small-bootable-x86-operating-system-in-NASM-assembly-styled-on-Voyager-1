#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <string.h>

int WINAPI WinMain(HINSTANCE instance, HINSTANCE previous, LPSTR command, int show)
{
    char module_path[MAX_PATH];
    char image_path[MAX_PATH];
    char qemu_path[MAX_PATH * 2];
    char program_files[MAX_PATH];
    char command_line[MAX_PATH * 3];
    STARTUPINFOA startup = {0};
    PROCESS_INFORMATION process = {0};
    DWORD length;

    (void)instance;
    (void)previous;
    (void)command;
    (void)show;

    length = GetModuleFileNameA(NULL, module_path, MAX_PATH);
    if (length == 0 || length >= MAX_PATH) {
        MessageBoxA(NULL, "Could not locate the launcher directory.", "Voyager-X86", MB_OK | MB_ICONERROR);
        return 1;
    }

    strcpy_s(image_path, sizeof(image_path), module_path);
    char *last_separator = strrchr(image_path, '\\');
    if (last_separator == NULL) {
        MessageBoxA(NULL, "Could not locate the disk image beside the launcher.", "Voyager-X86", MB_OK | MB_ICONERROR);
        return 1;
    }
    strcpy_s(last_separator + 1, sizeof(image_path) - (size_t)(last_separator + 1 - image_path), "voyager-x86.img");
    if (GetFileAttributesA(image_path) == INVALID_FILE_ATTRIBUTES) {
        MessageBoxA(NULL, "voyager-x86.img must be in the same folder as Voyager-X86.exe.", "Voyager-X86", MB_OK | MB_ICONERROR);
        return 1;
    }

    length = GetEnvironmentVariableA("ProgramFiles", program_files, MAX_PATH);
    if (length > 0 && length < MAX_PATH) {
        static const char suffix[] = "\\qemu\\qemu-system-i386.exe";
        size_t base_length = strlen(program_files);
        if (base_length + sizeof(suffix) <= sizeof(qemu_path)) {
            memcpy(qemu_path, program_files, base_length);
            memcpy(qemu_path + base_length, suffix, sizeof(suffix));
        } else {
            qemu_path[0] = '\0';
        }
    } else {
        qemu_path[0] = '\0';
    }
    if (qemu_path[0] == '\0' || GetFileAttributesA(qemu_path) == INVALID_FILE_ATTRIBUTES) {
        length = SearchPathA(NULL, "qemu-system-i386.exe", NULL, (DWORD)sizeof(qemu_path), qemu_path, NULL);
        if (length == 0 || length >= sizeof(qemu_path)) {
            MessageBoxA(NULL, "QEMU was not found. Install QEMU and try again.", "Voyager-X86", MB_OK | MB_ICONERROR);
            return 1;
        }
    }

    snprintf(command_line, sizeof(command_line), "\"%s\" -drive \"format=raw,file=%s,if=floppy\"", qemu_path, image_path);
    startup.cb = sizeof(startup);
    if (!CreateProcessA(qemu_path, command_line, NULL, NULL, FALSE, CREATE_NEW_PROCESS_GROUP,
                        NULL, NULL, &startup, &process)) {
        MessageBoxA(NULL, "QEMU could not be started.", "Voyager-X86", MB_OK | MB_ICONERROR);
        return 1;
    }

    CloseHandle(process.hThread);
    CloseHandle(process.hProcess);
    return 0;
}
