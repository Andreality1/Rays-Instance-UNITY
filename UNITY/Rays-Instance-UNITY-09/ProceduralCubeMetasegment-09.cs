using UnityEngine;

[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
public class ProceduralCubeMetasegment_09 : MonoBehaviour
{
    [Header("Shader & Material")]
    public Shader metaballShader;
    public Material metaballMaterial;

    [Header("Grid Layout")]
    public int gridWidth = 10;
    public int gridLength = 10;
    public float spacing = 4.5f;

    [Header("Visual Configurations")]
    [ColorUsage(true, true)] public Color metaballColor = new Color(1.0f, 0.6f, 0.0f, 1.0f); // Neon Amber
    [Range(0.01f, 0.4f)] public float baseLineRadius = 0.12f;

    [Header("Wireframe Settings")]
    [ColorUsage(true, true)] public Color wireframeColor = new Color(1.0f, 1.0f, 1.0f, 0.3f); // Translucent White
    [Range(0.001f, 0.02f)] public float wireframeThickness = 0.005f;

    private Mesh combinedMetacubeMesh;
    private Matrix4x4[] instancedMatrices;
    private RenderParams renderParams;
    private MaterialPropertyBlock propertyBlock;

    // True instanced array structures matching the GPU Uniform Buffers
    private Vector4[] colorArray;
    private float[] radiusArray;
    private Vector4[] wireColorArray;
    private float[] wireThicknessArray;

    void Start()
    {
        if (metaballMaterial == null && metaballShader != null)
        {
            metaballMaterial = new Material(metaballShader);
        }
        else if (metaballMaterial == null)
        {
            metaballShader = Shader.Find("Custom/ProceduralCubeMetasegment5");
            if (metaballShader != null)
                metaballMaterial = new Material(metaballShader);
            else
                Debug.LogError("Shader asset missing! Assign Custom/ProceduralCubeMetasegment5");
        }

        BuildInstanceMatrices();
        BuildCombinedMetacubeMesh();
        ConfigureRenderParameters();
    }

    void Update()
    {
        if (instancedMatrices == null || instancedMatrices.Length == 0 || metaballMaterial == null) 
            return;

        UpdateMaterialProperties();

        // Single optimized draw call invoking the uniform layout
        Graphics.RenderMeshInstanced(renderParams, combinedMetacubeMesh, 0, instancedMatrices);
    }

    void BuildCombinedMetacubeMesh()
    {
        float size = 0.5f; // Center mesh bounds perfectly at (0,0,0) local space
        Vector3[] vertices = new Vector3[24];
        int[] indices = new int[36];

        // Front Face
        vertices[0] = new Vector3(-size, -size,  size); vertices[1] = new Vector3( size, -size,  size);
        vertices[2] = new Vector3( size,  size,  size); vertices[3] = new Vector3(-size,  size,  size);
        // Back Face
        vertices[4] = new Vector3( size, -size, -size); vertices[5] = new Vector3(-size, -size, -size);
        vertices[6] = new Vector3(-size,  size, -size); vertices[7] = new Vector3( size,  size, -size);
        // Left Face
        vertices[8] = new Vector3(-size, -size, -size); vertices[9] = new Vector3(-size, -size,  size);
        vertices[10] = new Vector3(-size,  size,  size); vertices[11] = new Vector3(-size,  size, -size);
        // Right Face
        vertices[12] = new Vector3( size, -size,  size); vertices[13] = new Vector3( size, -size, -size);
        vertices[14] = new Vector3( size,  size, -size); vertices[15] = new Vector3( size,  size,  size);
        // Top Face
        vertices[16] = new Vector3(-size,  size,  size); vertices[17] = new Vector3( size,  size,  size);
        vertices[18] = new Vector3( size,  size, -size); vertices[19] = new Vector3(-size,  size, -size);
        // Bottom Face
        vertices[20] = new Vector3(-size, -size, -size); vertices[21] = new Vector3( size, -size, -size);
        vertices[22] = new Vector3( size, -size,  size); vertices[23] = new Vector3(-size, -size,  size);

        int triIdx = 0;
        for (int i = 0; i < 24; i += 4)
        {
            indices[triIdx + 0] = i + 0; indices[triIdx + 1] = i + 2; indices[triIdx + 2] = i + 1;
            indices[triIdx + 3] = i + 0; indices[triIdx + 4] = i + 3; indices[triIdx + 5] = i + 2;
            triIdx += 6;
        }

        combinedMetacubeMesh = new Mesh();
        combinedMetacubeMesh.name = "Procedural_Bounding_Cube_Array";
        combinedMetacubeMesh.vertices = vertices;
        combinedMetacubeMesh.triangles = indices;
        combinedMetacubeMesh.RecalculateBounds();
    }

    void BuildInstanceMatrices()
    {
        int count = gridWidth * gridLength;
        if (count > 1023) count = 1023; // Graphics.RenderMeshInstanced limit cap

        instancedMatrices = new Matrix4x4[count];
        
        // Initialize explicit arrays of exact matching count length
        colorArray = new Vector4[count];
        radiusArray = new float[count];
        wireColorArray = new Vector4[count];
        wireThicknessArray = new float[count];

        int index = 0;
        for (int z = 0; z < gridLength; z++)
        {
            for (int x = 0; x < gridWidth; x++)
            {
                if (index >= count) break;
                
                Vector3 position = new Vector3(x * spacing, 0f, z * spacing) + transform.position;
                instancedMatrices[index] = Matrix4x4.TRS(position, Quaternion.identity, Vector3.one);
                index++;
            }
        }
    }

    void ConfigureRenderParameters()
    {
        float totalWidth = gridWidth * spacing;
        float totalLength = gridLength * spacing;
        
        Bounds cullingBounds = new Bounds(
            transform.position + new Vector3(totalWidth * 0.5f, 0, totalLength * 0.5f), 
            new Vector3(totalWidth + 50f, 100f, totalLength + 50f)
        );

        propertyBlock = new MaterialPropertyBlock();

        renderParams = new RenderParams(metaballMaterial)
        {
            receiveShadows = false,
            shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off,
            worldBounds = cullingBounds,
            matProps = propertyBlock
        };
    }

    void UpdateMaterialProperties()
    {
        int count = instancedMatrices.Length;

        // Force fill every index registry cell explicitly to completely uniform values
        for (int i = 0; i < count; i++)
        {
            colorArray[i] = metaballColor;
            radiusArray[i] = baseLineRadius;
            wireColorArray[i] = wireframeColor;
            wireThicknessArray[i] = wireframeThickness;
        }

        // Push the formatted structural data arrays down to the GPU buffer
        propertyBlock.SetVectorArray("_Color", colorArray);
        propertyBlock.SetFloatArray("_LineRadius", radiusArray);
        propertyBlock.SetVectorArray("_WireColor", wireColorArray);
        propertyBlock.SetFloatArray("_WireThickness", wireThicknessArray);
    }
}