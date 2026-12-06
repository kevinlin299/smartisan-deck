#ifndef SD_DECK_DIAGNOSTICS_H
#define SD_DECK_DIAGNOSTICS_H

#include <stdbool.h>
#include <stdint.h>

#define SD_DIAGNOSTIC_REQUEST "com.xhtx.smartisandeck.diagnostic.request"
#define SD_DIAGNOSTIC_REPLY "com.xhtx.smartisandeck.diagnostic.reply"

// Hook bits, shared by the tweak and the diagnostics display.
#define SD_HOOK_COLUMNS 1
#define SD_HOOK_ROWS 2
#define SD_HOOK_DOCK 4
#define SD_HOOK_ICON 8

static inline uint32_t SDPackDiagnosticStatus(uint32_t columns, uint32_t rows, uint32_t scale,
                                              uint32_t radius, uint32_t installed, uint32_t invoked,
                                              uint32_t refresh, uint32_t hasRows) {
    return (columns & 15) | ((rows & 15) << 4) | ((scale & 127) << 8)
        | ((installed & 15) << 15) | ((invoked & 15) << 19) | ((refresh & 3) << 23)
        | ((hasRows & 1) << 25) | ((radius & 63) << 26);
}

static inline uint32_t SDDiagnosticColumns(uint32_t status) { return status & 15; }
static inline uint32_t SDDiagnosticRows(uint32_t status) { return (status >> 4) & 15; }
static inline uint32_t SDDiagnosticScale(uint32_t status) { return (status >> 8) & 127; }
static inline uint32_t SDDiagnosticInstalled(uint32_t status) { return (status >> 15) & 15; }
static inline uint32_t SDDiagnosticInvoked(uint32_t status) { return (status >> 19) & 15; }
static inline uint32_t SDDiagnosticRefresh(uint32_t status) { return (status >> 23) & 3; }
static inline uint32_t SDDiagnosticHasRows(uint32_t status) { return (status >> 25) & 1; }
static inline uint32_t SDDiagnosticRadius(uint32_t status) { return status >> 26; }

static inline uint64_t SDPackDiagnosticReply(uint32_t request, uint32_t status) {
    return ((uint64_t)request << 32) | status;
}

static inline bool SDReadDiagnosticReply(uint64_t reply, uint32_t request, uint32_t *status) {
    if (!request || (reply >> 32) != request) return false;
    *status = (uint32_t)reply;
    return true;
}

#endif
