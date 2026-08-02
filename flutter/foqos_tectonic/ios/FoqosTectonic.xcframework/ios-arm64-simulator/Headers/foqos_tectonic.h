#ifndef FOQOS_TECTONIC_H
#define FOQOS_TECTONIC_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

int32_t foqos_tectonic_compile(
    const uint8_t *source,
    size_t source_len,
    const char *working_dir,
    const char *bundle_path,
    uint8_t **out_pdf,
    size_t *out_pdf_len,
    char **out_error);

void foqos_tectonic_free_bytes(uint8_t *bytes, size_t len);
void foqos_tectonic_free_string(char *message);
const char *foqos_tectonic_bridge_version(void);

#ifdef __cplusplus
}
#endif

#endif
