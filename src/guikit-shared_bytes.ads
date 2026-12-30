with Ada.Containers.Vectors;
with Interfaces;

private with Ada.Finalization;
private with System.Atomic_Counters;

package Guikit.Shared_Bytes is
   --  Immutable, reference-counted byte buffers for decoded image pixels.
   --
   --  A thumbnail or icon carried in a draw command, a snapshot or a palette
   --  entry was a deep copy at every hop, so each frame rebuild copied every
   --  visible image again. A Bytes value is shared on copy instead: copying it
   --  only bumps a count, and the bytes are never modified after To_Shared.

   --  A plain byte vector, for building the bytes before sharing them.
   package Byte_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Interfaces.Unsigned_8,
      "="          => Interfaces."=");

   --  A shared, read-only byte buffer; the default value is empty.
   type Bytes is private;

   --  The empty buffer.
   Empty : constant Bytes;

   --  Contiguous storage for a generated image or mapped staging buffer.
   type Byte_Buffer is array (Positive range <>) of aliased Interfaces.Unsigned_8 with Convention => C;

   --  Fill a new retained buffer directly. The destination is valid only during Fill.
   --  @param Size Number of bytes to allocate.
   --  @param Fill Initializes every byte of the one-based destination.
   --  @return Immutable bytes, or Empty for zero size.
   function Create (Size : Natural; Fill : not null access procedure (Data : out Byte_Buffer)) return Bytes;

   --  Hand the bytes themselves, uncopied, to a reader of many of them.
   --
   --  @param Value The bytes; an empty value hands an empty buffer.
   --  @param Read Called once with them.
   procedure Query (Value : Bytes; Read : not null access procedure (Data : Byte_Buffer));

   --  Copy the retained data into an equally sized destination.
   --  @param Value Immutable source.
   --  @param Target Destination, exactly Length (Value) bytes.
   --  @exception Constraint_Error Target has a different length from Value.
   procedure Copy_To (Value : Bytes; Target : out Byte_Buffer);

   --  Share a copy of Value.
   --
   --  @param Value Bytes to share.
   --  @return A buffer holding Value; Empty when Value is empty.
   function To_Shared (Value : Byte_Vectors.Vector) return Bytes;

   --  Copy the bytes out, for an API that needs its own vector.
   --
   --  @param Value Buffer to read.
   --  @return A copy of the bytes.
   function To_Vector (Value : Bytes) return Byte_Vectors.Vector;

   --  Measure a retained buffer without copying its contents.
   --
   --  @param Value Buffer to measure.
   --  @return Number of bytes held.
   function Length (Value : Bytes) return Natural;

   --  Test whether the buffer contains any bytes.
   --
   --  @param Value Buffer to test.
   --  @return True when the buffer holds no bytes.
   function Is_Empty (Value : Bytes) return Boolean is (Length (Value) = 0);

   --  One byte, without copying the buffer.
   --
   --  @param Value Buffer to read.
   --  @param Index One-based position, at most Length (Value).
   --  @return The byte at Index.
   function Element (Value : Bytes; Index : Positive) return Interfaces.Unsigned_8
     with Pre => Index <= Length (Value);

   --  Compare buffer identity without inspecting the payload.
   --
   --  @param Left First retained buffer.
   --  @param Right Second retained buffer.
   --  @return True when both name the same allocation, or both are empty.
   function Same_Storage (Left, Right : Bytes) return Boolean;

   --  Which buffer Value is: every To_Shared makes a new number, and copies
   --  of a value keep it, so equal serials mean the same bytes without
   --  comparing them (a cache can key on it).
   --
   --  @param Value Buffer to identify.
   --  @return Its serial, or 0 for the empty buffer.
   function Serial (Value : Bytes) return Natural;

   --  Equal when both share one buffer or hold the same bytes.
   --
   --  @param Left First buffer.
   --  @param Right Second buffer.
   --  @return True when the contents are equal.
   overriding function "=" (Left, Right : Bytes) return Boolean;

private

   --  Reference-counted storage shared by buffer handles.
   --
   --  @field Size Allocated byte count.
   --  @field Count Atomic reference count.
   --  @field Serial Identity assigned to this allocation.
   --  @field Data One-based immutable byte payload.
   type Payload (Size : Natural) is record
      Count  : System.Atomic_Counters.Atomic_Counter;
      Serial : Natural := 0;
      Data   : Byte_Buffer (1 .. Size);
   end record;

   --  Reference to a shared allocation.
   type Payload_Access is access Payload;

   --  Controlled handle that owns one reference to a payload.
   --
   --  @field Ref Shared allocation or null for an empty buffer.
   type Bytes is new Ada.Finalization.Controlled with record
      Ref : Payload_Access := null;
   end record;

   --  Retain the shared allocation when copying a buffer handle.
   --
   --  @param Object Buffer handle whose reference count changes.
   overriding procedure Adjust (Object : in out Bytes);

   --  Release the reference held by this buffer handle.
   --
   --  @param Object Buffer handle whose reference count changes.
   overriding procedure Finalize (Object : in out Bytes);

   --  Handle with no backing allocation.
   Empty : constant Bytes := (Ada.Finalization.Controlled with Ref => null);

end Guikit.Shared_Bytes;
