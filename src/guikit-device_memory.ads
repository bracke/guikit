with Interfaces;
with System;

--  The device memory guikit's renderers allocate, counted across every
--  renderer in the process and kept within a limit the application sets, so a
--  GPU is not filled by atlases, vertex, readback and multisample buffers past
--  what the application allows. Memory the driver takes for itself
--  (swapchain images, pipelines, command buffers) is not seen here.
package Guikit.Device_Memory is

   subtype Amount is Interfaces.Unsigned_64;

   --  No limit: the default until Set_Limit is called.
   Unbounded : constant Amount := Amount'Last;

   --  The most blocks counted at once: a reservation past it is refused.
   Max_Blocks : constant := 256;

   --  Keep the blocks reserved from now on within Bytes. Blocks already held
   --  stay; each new reservation must fit under the new limit.
   --
   --  @param Bytes The limit, or Unbounded.
   procedure Set_Limit (Bytes : Amount);

   --  @return The limit Set_Limit last set, or Unbounded.
   function Limit return Amount;

   --  @return The bytes held or reserved now.
   function Used return Amount;

   --  @return The blocks held or reserved now.
   function Blocks return Natural;

   --  Set Bytes aside for a block about to be allocated.
   --
   --  @param Bytes The block's size.
   --  @return False, setting nothing aside, when Bytes does not fit under the
   --    limit or Max_Blocks are already held.
   function Reserve (Bytes : Amount) return Boolean;

   --  Give back a reservation of Bytes whose allocation failed.
   --
   --  @param Bytes What Reserve was given.
   procedure Cancel (Bytes : Amount);

   --  Record the block a reservation of Bytes became, so Release can give it
   --  back. A null Handle gives the reservation back instead.
   --
   --  @param Handle The device memory handle.
   --  @param Bytes What Reserve was given.
   procedure Record_Block (Handle : System.Address; Bytes : Amount);

   --  Give back what Handle holds. A handle never recorded, null included,
   --  gives back nothing.
   --
   --  @param Handle The device memory handle about to be freed.
   procedure Release (Handle : System.Address);

end Guikit.Device_Memory;
