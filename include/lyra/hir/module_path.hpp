#pragma once

#include <cstdint>
#include <string>

#include "lyra/base/time.hpp"
#include "lyra/base/id.hpp"
#include "lyra/source/span_id.hpp"

namespace lyra::hir {

using ModulePathId = base::Id<struct ModulePathIdTag>;

// An immutable, constant one-delay simple path published by a design element.
// Terminal names are external port names so a consumer binds them to the
// particular instance's port routes while constructing that instance.
struct ModulePathDecl {
  source::SpanId span;
  std::string source_port;
  std::string destination_port;
  std::int64_t delay_amount = 0;
  TimeResolution resolution;

  auto operator==(const ModulePathDecl&) const -> bool = default;
};

// A reference carried by a parent-side output connection. The path data stays
// in the child's unit signature and is not copied into each connection.
struct ModulePathRef {
  std::string unit_name;
  std::uint32_t declaration = 0;
  // The immutable declaration imported from the child's signature. Repeated
  // instances bind this one per unit while runtime state is still per object.
  ModulePathDecl timing;

  auto operator==(const ModulePathRef&) const -> bool = default;
};

}  // namespace lyra::hir
