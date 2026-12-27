import Igata.Draw
namespace Igata

class Themed (α : Type) where
  place : α → Nat

def Draw.renderIn [Themed α] (theme : α) (d : Draw Unit) : FloatArray :=
  Draw.render do Draw.wear (Themed.place theme); d
end Igata
