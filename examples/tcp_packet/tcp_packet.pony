"""
This example decodes a [TCP segment header](https://en.wikipedia.org/wiki/Transmission_Control_Protocol).

WARNING: Do not use that code to decode TCP packet as it has only be written to
test the provided example data and it has never been tested against real TCP
packet data. If you want to use it, TEST it!
"""

use "debug"
use "format"

use "../../bitsx"
use "../../assertx"


class TCPPacket
  """
  A TCP (Transmission Control Protocol) packet is composed of two parts:

  * The TCP protocol header.
  * The data load
  """
  let _header: TCPHeader
  let _data: (Array[U8]|None)

  new create(header: TCPHeader, data: (Array[U8]|None)) =>
    """
    Create new TCP packet from a header and data load.
    """
    _header = header
    _data = data


class TCPHeader
  """
  A TCP packet header.
  """
  let _header: Array[U32]
  let _options: (Array[U32]|None)

  new from_u32_array(header: Array[U32], options: (Array[U32]|None) = None) ? =>
    """
    Create a new TCP packer header. `header` must have exactly 5 items.
    """
    Assert(header.size() == 5, "The TCP header must have 5 fixed 32-bits items.")?
    _header = header
    _options = options

  fun ref apply(value: U32, i: USize, mask: BitMaskRange) ? =>
    """
    Use this function to change a value in the header bit-fields.
    `i` is the index of the header 32-bits word of the header.
    """
    _header(i)? = BitMaskDecoder[U32].update(_header(i)?, mask, value)

  fun source_port(): U32 =>
    try ArrayBitMaskDecoder[U32](_header, 0, (0, 16))? else 0 end

  fun destination_port(): U32 =>
    try ArrayBitMaskDecoder[U32](_header, 0, (16, 32))? else 0 end

  fun sequence_number(): U32 =>
    try ArrayBitMaskDecoder[U32](_header, 1, (0, 32))? else 0 end

  fun acknowledgement_number(): U32 =>
    try ArrayBitMaskDecoder[U32](_header, 2, (0, 32))? else 0 end

  fun data_offset(): U32 =>
    try ArrayBitMaskDecoder[U32](_header, 3, (4, 8))? else 0 end

  fun flags(): U16 =>
    """
    Retrieve the TCP flags in a 16 bits word, to be able to display them in a row
    like in many protocol decoders.

    There's a small problem because NS is a bit 0 from byte 0, while the other
    flags are from byte 1. So we assemble both parts to build the result.
    """
    (((if flag_NS() then 1 else 0 end) << 8) or
      try ArrayBitMaskDecoder[U32](_header, 3, (8, 16))? else 0 end).u16()

  fun flag_NS(): Bool =>
    try ArrayBitMaskDecoder[U32](_header, 3, (0, 1))? == 1 else false end

  fun flag_CWR(): Bool =>
    try ArrayBitMaskDecoder[U32](_header, 3, (15, 16))? == 1 else false end

  fun flag_ECE(): Bool =>
    try ArrayBitMaskDecoder[U32](_header, 3, (14, 15))? == 1 else false end

  fun flag_URG(): Bool =>
    try ArrayBitMaskDecoder[U32](_header, 3, (13, 14))? == 1 else false end

  fun flag_ACK(): Bool =>
    try ArrayBitMaskDecoder[U32](_header, 3, (12, 13))? == 1 else false end

  fun flag_PSH(): Bool =>
    try ArrayBitMaskDecoder[U32](_header, 3, (11, 12))? == 1 else false end

  fun flag_RST(): Bool =>
    try ArrayBitMaskDecoder[U32](_header, 3, (10, 11))? == 1 else false end

  fun flag_SYN(): Bool =>
    try ArrayBitMaskDecoder[U32](_header, 3, (9, 10))? == 1 else false end

  fun flag_FIN(): Bool =>
    try ArrayBitMaskDecoder[U32](_header, 3, (8, 9))? == 1 else false end

  fun window_size(): U32 =>
    try ArrayBitMaskDecoder[U32](_header, 3, (16, 32))? else 0 end

  fun checksum(): U32 =>
    try ArrayBitMaskDecoder[U32](_header, 4, (0, 16))? else 0 end

  fun urgent_pointer(): U32 =>
    try ArrayBitMaskDecoder[U32](_header, 4, (16, 32))? else 0 end


actor Main
  new create(env: Env) =>
    """
    Display the header content of a sample TCP packet.
    """
    env.out.print("Access various bit fields in a TCP packet.")

    // A sample TCP header
    let header_data = [as U32: 0x0017_A1C9; 0x0000_06ED; 0x0008_A830; 0x1020_1201; 0x0000_E46A]
    let header = try TCPHeader.from_u32_array(header_data)?
      else
        env.out.print("Can't create sample TCP packet! Aborting...")
        return
      end
    let packet = TCPPacket(header, None)
    // Here, `packet` is supposed to be a valid TCP packet...

    env.out.print("Source port: " + header.source_port().string())
    env.out.print("Destination port: " + header.destination_port().string())
    env.out.print("Sequence number: " + header.sequence_number().string())
    if header.flag_ACK() then
      env.out.print("Acknowledgement number: " + header.acknowledgement_number().string())
    end
    let flags = header.flags()
    env.out.print("Flags: " + Format.int[U16](flags, FormatBinaryBare where prec = 12, width = 12))
    env.out.print("  NS -----^          :" + header.flag_NS().string())
    env.out.print("  CWR -----^         :" + header.flag_CWR().string())
    env.out.print("  ECE ------^        :" + header.flag_ECE().string())
    env.out.print("  URG -------^       :" + header.flag_CWR().string())
    env.out.print("  ACK --------^      :" + header.flag_ACK().string())
    env.out.print("  PSH ---------^     :" + header.flag_PSH().string())
    env.out.print("  RST ----------^    :" + header.flag_RST().string())
    env.out.print("  SYN -----------^   :" + header.flag_SYN().string())
    env.out.print("  FIN ------------^  :" + header.flag_FIN().string())
    env.out.print("Window size: " + header.window_size().string())
    env.out.print("Checksum: " + header.checksum().string())
    if header.flag_URG() then
      env.out.print("Urgent pointer: " + header.urgent_pointer().string())
    end
