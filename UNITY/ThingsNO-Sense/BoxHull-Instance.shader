Shader "Custom/BoxHull-Instance"
{
    Properties
    {
        _LineColor ("Hull Color", Color) = (1.0, 0.6, 0.0, 1.0) // Neon Amber
        _LineRadius ("Line Radius (Unused)", Range(0.01, 0.5)) = 0.04
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        LOD 100

        Pass
        {
            Cull Back
            ZWrite On

            CGPROGRAM
            #pragma target 5.0
            
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_instancing
     
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;     
                float2 uv     : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float4 pos          : SV_POSITION;
                float3 localPos     : TEXCOORD0; 
                float3 cameraLocal  : TEXCOORD1;
                float3 pA           : TEXCOORD3;
                float3 pB           : TEXCOORD4;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            float4 _LineColor;
            float _LineRadius;

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);

                o.localPos = v.vertex.xyz;

                // Reconstruct exact mathematical baseline tracking axis from vertex Y height
                o.pA = float3(-2.25f, v.vertex.y, 0.0f);
                o.pB = float3( 2.25f, v.vertex.y, 0.0f);

                // Robust instance-aware Object space conversion for the camera position
                float4 worldCamera = float4(_WorldSpaceCameraPos, 1.0);
                o.cameraLocal = mul(unity_WorldToObject, worldCamera).xyz;

                o.pos = UnityObjectToClipPos(v.vertex);
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);

                // 1. Compute geometric face normals procedurally using cross product of screen-space derivatives.
                // This circumvents the custom line direction vector written into the mesh vertex normal data.
                float3 faceNormal = normalize(cross(ddx(i.localPos), ddy(i.localPos)));
                
                // 2. Define a standard directional light vector in object space for clear contour visibility
                float3 lightDir = normalize(float3(0.4, 1.0, 0.3));
                
                // 3. Use absolute dot product to ensure reliable lighting regardless of triangle winding/derivative orientation
                float diffuse = max(0.25, abs(dot(faceNormal, lightDir)));
                
                // 4. Return the flat-shaded hull color
                return fixed4(_LineColor.rgb * diffuse, _LineColor.a);
            }
            ENDCG
        }
    }
}