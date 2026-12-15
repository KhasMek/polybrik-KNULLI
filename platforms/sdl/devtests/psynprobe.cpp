// Loads one .psyn the way PsynLoader::ensurePluginLoaded does, plays one note, reports the output.
#include "psyn_plugin.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <map>
#include <sys/mman.h>
#include <vector>

static std::map<int, PsynParamDesc> g_params;
static std::map<int, float> g_set;
static int g_paramCount, g_slots, g_sections, g_channels;

static void* slotAlloc(size_t size, size_t align) { void* p = nullptr; return posix_memalign(&p, align < 8 ? 8 : align, size ? size : 1) ? nullptr : memset(p, 0, size); }
static void slotFree(void* p) { free(p); }
static bool getVal(const void*, int id, float* out)
{
    auto s = g_set.find(id);
    if (s != g_set.end()) { *out = s->second; return true; }
    auto it = g_params.find(id);
    if (it == g_params.end() || !it->second.has_default) return false;
    *out = it->second.default_value;
    return true;
}
static void setVal(void*, int id, bool has, float v, int) { if (has) g_set[id] = v; else g_set.erase(id); }
static bool getSample(const void*, int, PsynSampleData*) { return false; }
static void metaInfo(void*, int ch, bool, bool, int) { g_channels = ch; }
static void metaCount(void*, int n) { g_paramCount = n; }
static void metaParam(void*, int id, const PsynParamDesc* d) { g_params[id] = *d; }
static void metaSlot(void*, const PsynSampleSlotDesc*) { g_slots++; }
static void metaFlat(void*, const char*, const char*, const PsynLayoutElement*, int) { g_sections++; }
static int meta33(void*, const char*, const char*, const PsynLayoutElement*, int) { return g_sections++; }
static void meta33sub(void*, int, const char*, const PsynLayoutElement*, int) {}
static void metaMacro(void*, int, const PsynMacroDesc*) {}
static int32_t readFile(const char*, void*, uint32_t) { return -1; }
static int32_t writeFile(const char*, const void*, uint32_t) { return -1; }
static bool loadWav(const char*, int16_t**, uint32_t*, uint8_t*, uint32_t*) { return false; }
static void freeWav(int16_t*) {}

static void patchMov(uint8_t* loc, uint16_t imm16)
{
    uint16_t hw1, hw2;
    memcpy(&hw1, loc, 2); memcpy(&hw2, loc + 2, 2);
    hw1 = (uint16_t)((hw1 & ~0x040Fu) | (((imm16 >> 11) & 1u) << 10) | ((imm16 >> 12) & 0xFu));
    hw2 = (uint16_t)((hw2 & ~0x70FFu) | (((imm16 >> 8) & 7u) << 12) | (imm16 & 0xFFu));
    memcpy(loc, &hw1, 2); memcpy(loc + 2, &hw2, 2);
}
static double nowUs() { timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e6 + t.tv_nsec / 1e3; }

int main(int argc, char** argv)
{
    setvbuf(stdout, nullptr, _IONBF, 0);
    if (argc < 2) return 2;
    FILE* f = fopen(argv[1], "rb");
    if (!f) { perror(argv[1]); return 2; }
    PsynHeader h;
    if (fread(&h, 1, sizeof h, f) != sizeof h || h.magic != PSYN_MAGIC) { puts("bad header"); return 2; }
    size_t loaded = h.code_size + h.rodata_size + h.data_size, total = loaded + h.bss_size;
    printf("%.8s \"%.24s\" api %u flags %#x voices %u/%u code %u rodata %u data %u bss %u relocs %u init %u\n", h.code_name, h.display_name,
           h.api_version, h.flags, h.default_voices, h.max_voices, h.code_size, h.rodata_size, h.data_size, h.bss_size, h.reloc_count, h.init_array_count);
    auto* base = (uint8_t*)mmap(nullptr, total, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (base == MAP_FAILED) { perror("mmap rwx"); return 3; }
    if (fread(base, 1, loaded, f) != loaded) { puts("short image"); return 2; }
    std::vector<uint32_t> rel(h.reloc_count);
    if (fread(rel.data(), 4, rel.size(), f) != rel.size()) { puts("short relocs"); return 2; }
    uint32_t b = (uint32_t)(uintptr_t)base;
    int nAbs = 0, nMov = 0;
    for (size_t i = 0; i < rel.size(); i++)
    {
        uint32_t tag = rel[i] & 0xC0000000u, off = rel[i] & 0x3FFFFFFFu;
        if (tag == 0) { uint32_t v; memcpy(&v, base + off, 4); v += b; memcpy(base + off, &v, 4); nAbs++; }
        else if (tag == 0x40000000u || tag == 0x80000000u)
        {
            uint32_t target = rel[++i] + b;
            patchMov(base + off, tag == 0x40000000u ? (uint16_t)target : (uint16_t)(target >> 16));
            nMov++;
        }
    }
    __builtin___clear_cache((char*)base, (char*)base + total);
    printf("loaded at %p, %d abs32, %d movw/movt\n", base, nAbs, nMov);

    PsynHostApi host = {};
    host.api_version = PSYN_API_VERSION; host.sample_rate = 44100.0f; host.block_size = 128;
    host.slot_alloc = slotAlloc; host.slot_free = slotFree;
    host.patch_get_param_value = getVal; host.patch_get_param_final_value = getVal; host.patch_set_param_value = setVal; host.patch_get_sample = getSample;
    host.meta_set_info = metaInfo; host.meta_set_param_count = metaCount; host.meta_set_param = metaParam; host.meta_add_sample_slot = metaSlot;
    host.meta_add_flat_section = metaFlat; host.meta_add_33_section = meta33; host.meta_add_33_subsection = meta33sub; host.meta_set_default_macro = metaMacro;
    host.read_file = readFile; host.write_file = writeFile; host.load_wav_file = loadWav; host.free_wav_file = freeWav;

    puts("calling entry");
    const PsynPluginApi* api = ((PsynEntryFn)(uintptr_t)((b + h.entry_offset) | 1u))(&host);
    if (!api) { puts("entry returned null"); return 4; }
    auto* init = (const uint32_t*)(base + h.init_array_offset);
    for (uint32_t i = 0; i < h.init_array_count; i++) if (init[i]) ((void (*)())(uintptr_t)(init[i] | 1u))();
    puts("constructors done");
    int patch = 0;
    api->create_metadata(&patch, &patch);
    printf("metadata: %d params (%zu described), %d sample slots, %d sections, %d channels\n", g_paramCount, g_params.size(), g_slots, g_sections, g_channels);
    char txt[32] = "";
    if (!g_params.empty()) { auto& p = *g_params.begin(); api->format_param(&patch, p.first, p.second.default_value, txt, sizeof txt); printf("param %d \"%s\" default shows as \"%s\"\n", p.first, p.second.display_name, txt); }
    void* v = api->create_voice(0);
    if (!v) { puts("create_voice null"); return 5; }
    api->voice_set_patch(v, &patch);
    int withDefault = 0;
    for (auto& p : g_params) { if (p.second.has_default) withDefault++; if (api->voice_on_param_change) api->voice_on_param_change(v, p.first, p.second.has_default, p.second.default_value); }
    printf("params with a default: %d of %zu\n", withDefault, g_params.size());
    PsynVoiceContext ctx = { 120.0f, 2.0f };
    PsynMidiEvent on = { PSYN_MIDI_NOTE_ON, 0, 48, 110, 0, 0 }, off = { PSYN_MIDI_NOTE_OFF, 0, 48, 0, 0, 0 };
    api->voice_on_midi_event(v, &ctx, &on);
    printf("after note on: active %d, last note %d\n", api->voice_is_active ? (int)api->voice_is_active(v) : -1, api->voice_get_last_note ? api->voice_get_last_note(v) : -1);
    float L[128], R[128], a0[128], a1[128]; float* aux[2] = { a0, a1 };
    const int blocks = 44100 * 3 / 128;
    double peak = 0, sumsq = 0, worst = 0, totalUs = 0; long bad = 0;
    for (int i = 0; i < blocks; i++)
    {
        memset(L, 0, sizeof L); memset(R, 0, sizeof R); memset(a0, 0, sizeof a0); memset(a1, 0, sizeof a1);
        if (i == blocks * 2 / 3) api->voice_on_midi_event(v, &ctx, &off);
        double t0 = nowUs();
        api->voice_render_audio(v, &ctx, L, R, aux, 2);
        double dt = nowUs() - t0; totalUs += dt; if (dt > worst) worst = dt;
        for (int k = 0; k < 128; k++) { float s = L[k]; if (!std::isfinite(s)) { bad++; continue; } if (fabs(s) > peak) peak = fabs(s); sumsq += (double)s * s; }
    }
    printf("rendered %d blocks: peak %.4f rms %.4f non-finite %ld, mean %.0f us/block, worst %.0f us (block is 2902 us)\n", blocks, peak,
           sqrt(sumsq / (blocks * 128.0)), bad, totalUs / blocks, worst);
    api->destroy_voice(v);
    puts(peak > 0.001 && bad == 0 ? "RESULT ok" : "RESULT silent-or-bad");
    return 0;
}
