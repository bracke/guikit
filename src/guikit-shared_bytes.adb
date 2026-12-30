with Ada.Unchecked_Deallocation;

package body Guikit.Shared_Bytes is

   procedure Free is new Ada.Unchecked_Deallocation (Payload, Payload_Access);

   --  Hands out serials; buffers are made from more than one task.
   protected Serials is
      procedure Next (Value : out Natural);
   private
      Last : Natural := 0;
   end Serials;

   protected body Serials is
      procedure Next (Value : out Natural) is
      begin
         Last := (if Last = Natural'Last then 1 else Last + 1);
         Value := Last;
      end Next;
   end Serials;

   function Create (Size : Natural; Fill : not null access procedure (Data : out Byte_Buffer)) return Bytes is
   begin
      if Size = 0 then
         return Empty;
      end if;
      return Result : Bytes do
         Result.Ref := new Payload (Size);
         Serials.Next (Result.Ref.Serial);
         Fill (Result.Ref.Data);
      end return;
   end Create;

   procedure Query (Value : Bytes; Read : not null access procedure (Data : Byte_Buffer)) is
      Nothing : constant Byte_Buffer (1 .. 0) := [others => 0];
   begin
      if Value.Ref = null then
         Read (Nothing);
      else
         Read (Value.Ref.Data);
      end if;
   end Query;

   procedure Copy_To (Value : Bytes; Target : out Byte_Buffer) is
   begin
      if Target'Length /= Value.Length then
         raise Constraint_Error;
      elsif Target'Length > 0 then
         Target := Value.Ref.Data;
      end if;
   end Copy_To;

   function To_Shared (Value : Byte_Vectors.Vector) return Bytes is
      procedure Fill (Data : out Byte_Buffer) is
      begin
         for Index in Data'Range loop
            Data (Index) := Value.Element (Index);
         end loop;
      end Fill;
   begin
      return Create (Natural (Value.Length), Fill'Access);
   end To_Shared;

   function To_Vector (Value : Bytes) return Byte_Vectors.Vector is
   begin
      return Result : Byte_Vectors.Vector do
         if Value.Ref /= null then
            Result.Reserve_Capacity (Ada.Containers.Count_Type (Value.Length));
            for B of Value.Ref.Data loop
               Result.Append (B);
            end loop;
         end if;
      end return;
   end To_Vector;

   function Length (Value : Bytes) return Natural is
     (if Value.Ref = null then 0 else Value.Ref.Size);

   function Same_Storage (Left, Right : Bytes) return Boolean is (Left.Ref = Right.Ref);

   function Serial (Value : Bytes) return Natural is
     (if Value.Ref = null then 0 else Value.Ref.Serial);

   function Element (Value : Bytes; Index : Positive) return Interfaces.Unsigned_8 is
     (Value.Ref.Data (Index));

   overriding function "=" (Left, Right : Bytes) return Boolean is
   begin
      if Left.Ref = Right.Ref then
         return True;
      elsif Left.Ref = null or else Right.Ref = null then
         return Length (Left) = 0 and then Length (Right) = 0;
      end if;
      return Left.Ref.Data = Right.Ref.Data;
   end "=";

   overriding procedure Adjust (Object : in out Bytes) is
   begin
      if Object.Ref /= null then
         System.Atomic_Counters.Increment (Object.Ref.Count);
      end if;
   end Adjust;

   overriding procedure Finalize (Object : in out Bytes) is
      Ref : Payload_Access := Object.Ref;
   begin
      --  Finalize may run more than once on one object; clear first.
      Object.Ref := null;
      if Ref /= null and then System.Atomic_Counters.Decrement (Ref.Count) then
         Free (Ref);
      end if;
   end Finalize;

end Guikit.Shared_Bytes;
