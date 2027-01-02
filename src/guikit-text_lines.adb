with Ada.Characters.Handling;
with Ada.Unchecked_Deallocation;

package body Guikit.Text_Lines is

   procedure Free is new Ada.Unchecked_Deallocation (Payload, Payload_Access);

   --  Another list on the same lines keeps them as they are.
   procedure Make_Own (Object : in out List) is
   begin
      if Object.Ref = null or else not System.Atomic_Counters.Is_One (Object.Ref.Count) then
         declare
            Own : List;
         begin
            Own.Ref := new Payload;
            if Object.Ref /= null then
               Own.Ref.Lines := Object.Ref.Lines;
               Guikit.Text_Preview.Copy_Styles (Object.Ref.Rows, Own.Ref.Rows);
            end if;
            Object := Own;
         end;
      end if;
   end Make_Own;

   procedure Append (Object : in out List; Line : Ada.Strings.Unbounded.Unbounded_String) is
   begin
      Make_Own (Object);
      Object.Ref.Lines.Append (Line);
   end Append;

   procedure Append
     (Object : in out List;
      Line   : Ada.Strings.Unbounded.Unbounded_String;
      Style  : Guikit.Text_Preview.Line_Style) is
   begin
      Append (Object, Line);
      Guikit.Text_Preview.Set_Style (Object.Ref.Rows, Length (Object), Style);
   end Append;

   procedure Clear (Object : in out List) is
   begin
      Finalize (Object);
   end Clear;

   function Length (Object : List) return Natural is
     (if Object.Ref = null then 0 else Natural (Object.Ref.Lines.Length));

   function Element (Object : List; Index : Positive) return Ada.Strings.Unbounded.Unbounded_String is
     (Object.Ref.Lines.Element (Index));

   function Style_Of (Object : List; Index : Positive) return Guikit.Text_Preview.Line_Style is
     (Guikit.Text_Preview.Style_Of (Object.Ref.Rows, Index));

   function Source_Of (Object : List; Index : Positive) return Positive is
     (Guikit.Text_Preview.Source_Of (Object.Ref.Rows, Index));

   function Line_Showing (Object : List; Source : Positive) return Natural is
      Low  : Natural := 0;
      High : Natural := Length (Object);
   begin
      --  The lines are in the source's order.
      while Low < High loop
         declare
            Middle : constant Positive := Low + (High - Low + 1) / 2;
         begin
            if Source_Of (Object, Middle) <= Source then
               Low := Middle;
            else
               High := Middle - 1;
            end if;
         end;
      end loop;
      return Natural'Min (Natural'Max (1, Low), Length (Object));
   end Line_Showing;

   function Line_Called (Object : List; Anchor : String) return Natural is
      use Ada.Characters.Handling;
      Wanted : constant String := To_Lower (Anchor);
   begin
      for Index in 1 .. (if Wanted = "" then 0 else Length (Object)) loop
         if To_Lower (Ada.Strings.Unbounded.To_String (Style_Of (Object, Index).Anchor)) = Wanted then
            return Index;
         end if;
      end loop;
      return 0;
   end Line_Called;

   procedure Set_Picture_Size (Object : in out List; Picture : String; Width, Height : Positive) is
      use type Ada.Strings.Unbounded.Unbounded_String;
   begin
      if Picture = "" or else Is_Empty (Object) then
         return;
      end if;
      Make_Own (Object);
      for Index in 1 .. Length (Object) loop
         declare
            Style : Guikit.Text_Preview.Line_Style := Style_Of (Object, Index);
         begin
            if Style.Picture = Picture then
               Style.Picture_Width := Width;
               Style.Picture_Height := Height;
               Guikit.Text_Preview.Set_Style (Object.Ref.Rows, Index, Style);
            end if;
         end;
      end loop;
   end Set_Picture_Size;

   function Rows (Object : List) return Guikit.Text_Preview.Wrapping_Access is
     (if Object.Ref = null then null else Object.Ref.Rows'Unchecked_Access);

   overriding function "=" (Left, Right : List) return Boolean is
      use type Line_Vectors.Vector;
   begin
      return Left.Ref = Right.Ref
        or else (Length (Left) = Length (Right)
                 and then (Length (Left) = 0
                           or else (Left.Ref.Lines = Right.Ref.Lines
                                    and then Guikit.Text_Preview.Same_Styles (Left.Ref.Rows, Right.Ref.Rows))));
   end "=";

   overriding procedure Adjust (Object : in out List) is
   begin
      if Object.Ref /= null then
         System.Atomic_Counters.Increment (Object.Ref.Count);
      end if;
   end Adjust;

   overriding procedure Finalize (Object : in out List) is
      Ref : Payload_Access := Object.Ref;
   begin
      --  Finalize may run more than once on one object; clear first.
      Object.Ref := null;
      if Ref /= null and then System.Atomic_Counters.Decrement (Ref.Count) then
         Free (Ref);
      end if;
   end Finalize;

end Guikit.Text_Lines;
