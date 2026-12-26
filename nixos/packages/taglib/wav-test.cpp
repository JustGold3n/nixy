#include <cassert>
#include <fstream>
#include <id3v2tag.h>
#include <wavfile.h>

int main() {
  // Upstream's tests/data/invalid-chunk.wav from commit dfa33bec0806.
  const char data[] =
      "\x52\x49\x46\x46\x38\x04\x00\x00\x57\x41\x56\x45\x69\x64\x33\x20"
      "\x02\x00\x00\x00\xff\xff\x86\x61\x74\x60\xff\xf2\x00\x00\x49\x44"
      "\x33\x00\x00\x52\x49\x46\x40\x00";
  std::ofstream("malformed.wav", std::ios::binary).write(data, sizeof(data) - 1);
  {
    TagLib::RIFF::WAV::File file("malformed.wav");
    assert(file.hasID3v2Tag());
    file.ID3v2Tag()->setTitle("Title");
    file.save();
  }
  TagLib::RIFF::WAV::File reopened("malformed.wav");
  assert(!reopened.hasID3v2Tag());
}
