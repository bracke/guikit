with Ada.Unchecked_Deallocation;

package body Guikit.Text_Lines is

   procedure Free is new Ada.Unchecked_Deallocation (Payload, Payload_Access);

   procedure Append (Object : in out List; Line : Ada.Strings.Unbounded.Unbounded_String) is
   begin
      --  Another list on the same lines keeps them as they are.
      if Object.Ref = null or else not System.Atomic_Counters.Is_One (Object.Ref.Count) then
         declare
            Own : List;
         begin
            Own.Ref := new Payload;
            if Object.Ref /= null then
               Own.Ref.Lines := Object.Ref.Lines;
            end if;
            Object := Own;
         end;
      end if;
      Object.Ref.Lines.Append (Line);
   end Append;

   procedure Clear (Object : in out List) is
   begin
      Finalize (Object);
   end Clear;

   function Length (Object : List) return Natural is
     (if Object.Ref = null then 0 else Natural (Object.Ref.Lines.Length));

   function Element (Object : List; Index : Positive) return Ada.Strings.Unbounded.Unbounded_String is
     (Object.Ref.Lines.Element (Index));

   function Rows (Object : List) return Guikit.Text_Preview.Wrapping_Access is
     (if Object.Ref = null then null else Object.Ref.Rows'Unchecked_Access);

   overriding function "=" (Left, Right : List) return Boolean is
      use type Line_Vectors.Vector;
   begin
      return Left.Ref = Right.Ref
        or else (Length (Left) = Length (Right)
                 and then (Length (Left) = 0 or else Left.Ref.Lines = Right.Ref.Lines));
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
