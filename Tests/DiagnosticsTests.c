#include <assert.h>
#include <stdio.h>

#include "../Sources/Shared/DeckDiagnostics.h"

int main(void) {
    const uint32_t payload = SDPackDiagnosticStatus(6, 8, 100, 40, 15, 11, 2, 1);
    assert(SDDiagnosticColumns(payload) == 6);
    assert(SDDiagnosticRows(payload) == 8);
    assert(SDDiagnosticScale(payload) == 100);
    assert(SDDiagnosticRadius(payload) == 40);
    assert(SDDiagnosticInstalled(payload) == 15);
    assert(SDDiagnosticInvoked(payload) == 11);
    assert(SDDiagnosticRefresh(payload) == 2);
    assert(SDDiagnosticHasRows(payload) == 1);

    const uint32_t defaults = SDPackDiagnosticStatus(4, 5, 88, 22, 0, 0, 0, 0);
    assert(SDDiagnosticColumns(defaults) == 4);
    assert(SDDiagnosticRows(defaults) == 5);
    assert(SDDiagnosticScale(defaults) == 88);
    assert(SDDiagnosticRadius(defaults) == 22);
    assert(SDDiagnosticInstalled(defaults) == 0);
    assert(SDDiagnosticInvoked(defaults) == 0);
    assert(SDDiagnosticRefresh(defaults) == 0);
    assert(SDDiagnosticHasRows(defaults) == 0);

    // UIKit-only invalidation must not look like a direct icon layout call.
    const uint32_t deferred = SDPackDiagnosticStatus(3, 4, 80, 40, 7, 7, 3, 1);
    assert(SDDiagnosticRefresh(deferred) == 3);
    assert(SDDiagnosticHasRows(deferred) == 1);
    assert(SDDiagnosticRadius(deferred) == 40);

    const uint32_t request = UINT32_MAX;
    const uint64_t reply = SDPackDiagnosticReply(request, payload);
    uint32_t decoded = 0;
    assert(!SDReadDiagnosticReply(0, request, &decoded));
    assert(!SDReadDiagnosticReply(reply, request - 1, &decoded));
    assert(decoded == 0);
    assert(SDReadDiagnosticReply(reply, request, &decoded));
    assert(decoded == payload);
    puts("Diagnostic payload tests passed");
}
