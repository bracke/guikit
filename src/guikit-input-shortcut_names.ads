--  A keyboard shortcut as a person reads it ("Ctrl+Shift+N", "F5"): the
--  wording every app's menus, palette and tooltips share. The app supplies
--  the words for modifiers and named keys from its own catalogue.
package Guikit.Input.Shortcut_Names is

   --  A key's name in catalogue keys and stored settings: lower case, no
   --  separators ("a", "5", "f5", "return", "pageup").
   --
   --  @param Key The key.
   --  @return Its token; empty for Key_Unknown.
   function Key_Token (Key : Key_Code) return String;

   --  A shortcut in the usual Ctrl, Shift, Alt, Super order, its parts joined
   --  by "+". A letter or digit is shown as printed on the key, a function
   --  key as "F5", comma, equal and minus as their signs; any other key and
   --  every modifier is worded by Name_Of.
   --
   --  @param Key The shortcut's key.
   --  @param Modifiers The modifiers held with it.
   --  @param Name_Of The word for a catalogue key: "key.modifier.control",
   --  "key.modifier.shift", "key.modifier.alt", "key.modifier.meta", or
   --  "key.name." followed by a key's token.
   --  @return The shortcut as shown; empty for Key_Unknown.
   function Display_Text
     (Key       : Key_Code;
      Modifiers : Modifier_Set;
      Name_Of   : not null access function (Catalogue_Key : String) return String)
      return String;

end Guikit.Input.Shortcut_Names;
